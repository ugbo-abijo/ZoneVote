;; title: ZoneVote
;; version: 1.0.0
;; summary: Municipal governance contract for zoning decisions and urban development approvals
;; description: Features public comment periods, transparent voting on land-use changes,
;;              proposal lifecycle management, and stakeholder participation tracking

;; ==================== TRAITS ====================

;; ==================== CONSTANTS ====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u102))
(define-constant ERR-COMMENT-PERIOD-CLOSED (err u103))
(define-constant ERR-VOTING-NOT-OPEN (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INVALID-ZONE-TYPE (err u106))
(define-constant ERR-INVALID-PROPOSAL-DATA (err u107))
(define-constant ERR-COMMENT-NOT-FOUND (err u108))
(define-constant ERR-VOTING-STILL-OPEN (err u109))
(define-constant ERR-ALREADY-FINALIZED (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-NOT-STAKEHOLDER (err u112))
(define-constant ERR-ALREADY-REGISTERED (err u113))

;; Proposal status constants
(define-constant STATUS-DRAFT u0)
(define-constant STATUS-COMMENT-PERIOD u1)
(define-constant STATUS-VOTING u2)
(define-constant STATUS-APPROVED u3)
(define-constant STATUS-REJECTED u4)
(define-constant STATUS-CANCELLED u5)

;; Zone type constants
(define-constant ZONE-RESIDENTIAL u1)
(define-constant ZONE-COMMERCIAL u2)
(define-constant ZONE-INDUSTRIAL u3)
(define-constant ZONE-MIXED-USE u4)
(define-constant ZONE-AGRICULTURAL u5)
(define-constant ZONE-RECREATIONAL u6)
(define-constant ZONE-INSTITUTIONAL u7)

;; Time constants (in blocks, ~10 min per block)
(define-constant DEFAULT-COMMENT-PERIOD u1008)  ;; ~7 days
(define-constant DEFAULT-VOTING-PERIOD u1008)   ;; ~7 days
(define-constant MIN-COMMENT-PERIOD u144)       ;; ~1 day
(define-constant MIN-VOTING-PERIOD u144)        ;; ~1 day

;; Voting thresholds
(define-constant APPROVAL-THRESHOLD u60)        ;; 60% approval required
(define-constant MIN-PARTICIPATION u10)         ;; Minimum 10% of stakeholders must vote

;; ==================== DATA VARIABLES ====================

;; Contract administrator
(define-data-var contract-admin principal tx-sender)

;; Proposal counter for unique IDs
(define-data-var proposal-counter uint u0)

;; Comment counter for unique IDs
(define-data-var comment-counter uint u0)

;; Total registered stakeholders
(define-data-var total-stakeholders uint u0)

;; ==================== DATA MAPS ====================

;; Main proposal storage
(define-map proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        location: (string-ascii 200),
        current-zone: uint,
        proposed-zone: uint,
        status: uint,
        comment-start-block: uint,
        comment-end-block: uint,
        voting-start-block: uint,
        voting-end-block: uint,
        votes-for: uint,
        votes-against: uint,
        total-comments: uint,
        created-at: uint,
        finalized-at: uint
    }
)

;; Registered stakeholders (property owners, residents, businesses)
(define-map stakeholders
    { stakeholder: principal }
    {
        registered-at: uint,
        stakeholder-type: (string-ascii 20),
        ward: uint,
        voting-power: uint,
        is-active: bool
    }
)

;; Track votes per proposal per voter
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,
        voted-at: uint,
        voting-power: uint
    }
)

;; Public comments on proposals
(define-map comments
    { comment-id: uint }
    {
        proposal-id: uint,
        commenter: principal,
        content: (string-ascii 500),
        sentiment: (string-ascii 20),
        created-at: uint,
        is-stakeholder: bool
    }
)

;; Track comments per proposal
(define-map proposal-comments
    { proposal-id: uint, index: uint }
    { comment-id: uint }
)

;; Municipal officials with special privileges
(define-map officials
    { official: principal }
    {
        role: (string-ascii 50),
        department: (string-ascii 50),
        appointed-at: uint,
        is-active: bool
    }
)

;; ==================== PRIVATE FUNCTIONS ====================

;; Check if caller is admin
(define-private (is-admin)
    (is-eq tx-sender (var-get contract-admin))
)

;; Check if caller is a registered official
(define-private (is-official (caller principal))
    (match (map-get? officials { official: caller })
        official-data (get is-active official-data)
        false
    )
)

;; Check if caller is a registered stakeholder
(define-private (is-stakeholder (caller principal))
    (match (map-get? stakeholders { stakeholder: caller })
        stakeholder-data (get is-active stakeholder-data)
        false
    )
)

;; Validate zone type
(define-private (is-valid-zone (zone uint))
    (and (>= zone ZONE-RESIDENTIAL) (<= zone ZONE-INSTITUTIONAL))
)

;; Get proposal status based on current block (read-only for external queries)
(define-read-only (get-effective-status (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        (let
            (
                (current-block stacks-block-height)
                (status (get status proposal))
            )
            (if (or (is-eq status STATUS-APPROVED)
                    (is-eq status STATUS-REJECTED)
                    (is-eq status STATUS-CANCELLED))
                status
                (if (and (is-eq status STATUS-COMMENT-PERIOD)
                         (> current-block (get comment-end-block proposal)))
                    STATUS-VOTING
                    status
                )
            )
        )
        STATUS-DRAFT
    )
)

;; ==================== PUBLIC FUNCTIONS ====================

;; Register a new stakeholder
(define-public (register-stakeholder
    (stakeholder-type (string-ascii 20))
    (ward uint))
    (let
        (
            (caller tx-sender)
            (current-count (var-get total-stakeholders))
        )
        (asserts! (is-none (map-get? stakeholders { stakeholder: caller })) ERR-ALREADY-REGISTERED)
        (map-set stakeholders
            { stakeholder: caller }
            {
                registered-at: stacks-block-height,
                stakeholder-type: stakeholder-type,
                ward: ward,
                voting-power: u1,
                is-active: true
            }
        )
        (var-set total-stakeholders (+ current-count u1))
        (ok true)
    )
)

;; Add a municipal official (admin only)
(define-public (add-official
    (official principal)
    (role (string-ascii 50))
    (department (string-ascii 50)))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (map-set officials
            { official: official }
            {
                role: role,
                department: department,
                appointed-at: stacks-block-height,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Remove a municipal official (admin only)
(define-public (remove-official (official principal))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (match (map-get? officials { official: official })
            official-data
            (begin
                (map-set officials
                    { official: official }
                    (merge official-data { is-active: false })
                )
                (ok true)
            )
            ERR-NOT-AUTHORIZED
        )
    )
)

;; Create a new zoning proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (location (string-ascii 200))
    (current-zone uint)
    (proposed-zone uint)
    (comment-duration uint)
    (voting-duration uint))
    (let
        (
            (caller tx-sender)
            (new-id (+ (var-get proposal-counter) u1))
            (comment-period (if (< comment-duration MIN-COMMENT-PERIOD) DEFAULT-COMMENT-PERIOD comment-duration))
            (vote-period (if (< voting-duration MIN-VOTING-PERIOD) DEFAULT-VOTING-PERIOD voting-duration))
        )
        ;; Must be official or stakeholder to create proposal
        (asserts! (or (is-official caller) (is-stakeholder caller) (is-admin)) ERR-NOT-AUTHORIZED)
        ;; Validate zone types
        (asserts! (is-valid-zone current-zone) ERR-INVALID-ZONE-TYPE)
        (asserts! (is-valid-zone proposed-zone) ERR-INVALID-ZONE-TYPE)
        ;; Validate title is not empty
        (asserts! (> (len title) u0) ERR-INVALID-PROPOSAL-DATA)

        (map-set proposals
            { proposal-id: new-id }
            {
                proposer: caller,
                title: title,
                description: description,
                location: location,
                current-zone: current-zone,
                proposed-zone: proposed-zone,
                status: STATUS-DRAFT,
                comment-start-block: u0,
                comment-end-block: u0,
                voting-start-block: u0,
                voting-end-block: u0,
                votes-for: u0,
                votes-against: u0,
                total-comments: u0,
                created-at: stacks-block-height,
                finalized-at: u0
            }
        )
        (var-set proposal-counter new-id)
        (ok new-id)
    )
)

;; Open comment period for a proposal (proposer or official only)
(define-public (open-comment-period (proposal-id uint) (duration uint))
    (let
        (
            (caller tx-sender)
            (actual-duration (if (< duration MIN-COMMENT-PERIOD) DEFAULT-COMMENT-PERIOD duration))
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Only proposer, officials, or admin can open comment period
                (asserts! (or (is-eq caller (get proposer proposal))
                             (is-official caller)
                             (is-admin))
                         ERR-NOT-AUTHORIZED)
                ;; Must be in draft status
                (asserts! (is-eq (get status proposal) STATUS-DRAFT) ERR-PROPOSAL-NOT-ACTIVE)

                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal {
                        status: STATUS-COMMENT-PERIOD,
                        comment-start-block: stacks-block-height,
                        comment-end-block: (+ stacks-block-height actual-duration)
                    })
                )
                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Submit a public comment on a proposal
(define-public (submit-comment
    (proposal-id uint)
    (content (string-ascii 500))
    (sentiment (string-ascii 20)))
    (let
        (
            (caller tx-sender)
            (new-comment-id (+ (var-get comment-counter) u1))
            (caller-is-stakeholder (is-stakeholder caller))
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Must be in comment period
                (asserts! (is-eq (get status proposal) STATUS-COMMENT-PERIOD) ERR-COMMENT-PERIOD-CLOSED)
                ;; Must be within comment period timeframe
                (asserts! (<= stacks-block-height (get comment-end-block proposal)) ERR-COMMENT-PERIOD-CLOSED)
                ;; Validate content
                (asserts! (> (len content) u0) ERR-INVALID-PROPOSAL-DATA)

                ;; Store the comment
                (map-set comments
                    { comment-id: new-comment-id }
                    {
                        proposal-id: proposal-id,
                        commenter: caller,
                        content: content,
                        sentiment: sentiment,
                        created-at: stacks-block-height,
                        is-stakeholder: caller-is-stakeholder
                    }
                )

                ;; Link comment to proposal
                (map-set proposal-comments
                    { proposal-id: proposal-id, index: (get total-comments proposal) }
                    { comment-id: new-comment-id }
                )

                ;; Update proposal comment count
                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal { total-comments: (+ (get total-comments proposal) u1) })
                )

                (var-set comment-counter new-comment-id)
                (ok new-comment-id)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Open voting period (after comment period ends)
(define-public (open-voting (proposal-id uint) (duration uint))
    (let
        (
            (caller tx-sender)
            (actual-duration (if (< duration MIN-VOTING-PERIOD) DEFAULT-VOTING-PERIOD duration))
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Only officials or admin can open voting
                (asserts! (or (is-official caller) (is-admin)) ERR-NOT-AUTHORIZED)
                ;; Must be in comment period status
                (asserts! (is-eq (get status proposal) STATUS-COMMENT-PERIOD) ERR-PROPOSAL-NOT-ACTIVE)
                ;; Comment period must have ended
                (asserts! (> stacks-block-height (get comment-end-block proposal)) ERR-COMMENT-PERIOD-CLOSED)

                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal {
                        status: STATUS-VOTING,
                        voting-start-block: stacks-block-height,
                        voting-end-block: (+ stacks-block-height actual-duration)
                    })
                )
                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Cast a vote on a proposal (stakeholders only)
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (caller tx-sender)
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Must be a registered stakeholder
                (asserts! (is-stakeholder caller) ERR-NOT-STAKEHOLDER)
                ;; Must be in voting status
                (asserts! (is-eq (get status proposal) STATUS-VOTING) ERR-VOTING-NOT-OPEN)
                ;; Must be within voting period
                (asserts! (<= stacks-block-height (get voting-end-block proposal)) ERR-VOTING-NOT-OPEN)
                ;; Must not have already voted
                (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) ERR-ALREADY-VOTED)

                (let
                    (
                        (voter-data (unwrap! (map-get? stakeholders { stakeholder: caller }) ERR-NOT-STAKEHOLDER))
                        (voting-power (get voting-power voter-data))
                    )
                    ;; Record the vote
                    (map-set votes
                        { proposal-id: proposal-id, voter: caller }
                        {
                            vote: vote-for,
                            voted-at: stacks-block-height,
                            voting-power: voting-power
                        }
                    )

                    ;; Update proposal vote counts
                    (if vote-for
                        (map-set proposals
                            { proposal-id: proposal-id }
                            (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
                        )
                        (map-set proposals
                            { proposal-id: proposal-id }
                            (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
                        )
                    )
                    (ok true)
                )
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Finalize a proposal after voting ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (caller tx-sender)
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Only officials or admin can finalize
                (asserts! (or (is-official caller) (is-admin)) ERR-NOT-AUTHORIZED)
                ;; Must be in voting status
                (asserts! (is-eq (get status proposal) STATUS-VOTING) ERR-VOTING-NOT-OPEN)
                ;; Voting period must have ended
                (asserts! (> stacks-block-height (get voting-end-block proposal)) ERR-VOTING-STILL-OPEN)

                (let
                    (
                        (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                        (approval-percentage (if (> total-votes u0)
                            (/ (* (get votes-for proposal) u100) total-votes)
                            u0
                        ))
                        (final-status (if (>= approval-percentage APPROVAL-THRESHOLD)
                            STATUS-APPROVED
                            STATUS-REJECTED
                        ))
                    )
                    (map-set proposals
                        { proposal-id: proposal-id }
                        (merge proposal {
                            status: final-status,
                            finalized-at: stacks-block-height
                        })
                    )
                    (ok final-status)
                )
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Cancel a proposal (proposer or admin only, before finalization)
(define-public (cancel-proposal (proposal-id uint))
    (let
        (
            (caller tx-sender)
        )
        (match (map-get? proposals { proposal-id: proposal-id })
            proposal
            (begin
                ;; Only proposer or admin can cancel
                (asserts! (or (is-eq caller (get proposer proposal)) (is-admin)) ERR-NOT-AUTHORIZED)
                ;; Cannot cancel already finalized proposals
                (asserts! (and (not (is-eq (get status proposal) STATUS-APPROVED))
                              (not (is-eq (get status proposal) STATUS-REJECTED))
                              (not (is-eq (get status proposal) STATUS-CANCELLED)))
                         ERR-ALREADY-FINALIZED)

                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal {
                        status: STATUS-CANCELLED,
                        finalized-at: stacks-block-height
                    })
                )
                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)

;; Update stakeholder voting power (admin only)
(define-public (update-voting-power (stakeholder principal) (new-power uint))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (match (map-get? stakeholders { stakeholder: stakeholder })
            stakeholder-data
            (begin
                (map-set stakeholders
                    { stakeholder: stakeholder }
                    (merge stakeholder-data { voting-power: new-power })
                )
                (ok true)
            )
            ERR-NOT-STAKEHOLDER
        )
    )
)

;; ==================== READ-ONLY FUNCTIONS ====================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get stakeholder details
(define-read-only (get-stakeholder (stakeholder principal))
    (map-get? stakeholders { stakeholder: stakeholder })
)

;; Get official details
(define-read-only (get-official (official principal))
    (map-get? officials { official: official })
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get comment by ID
(define-read-only (get-comment (comment-id uint))
    (map-get? comments { comment-id: comment-id })
)

;; Get comment ID from proposal index
(define-read-only (get-proposal-comment (proposal-id uint) (index uint))
    (map-get? proposal-comments { proposal-id: proposal-id, index: index })
)

;; Get current proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get total stakeholder count
(define-read-only (get-stakeholder-count)
    (var-get total-stakeholders)
)

;; Get comment count
(define-read-only (get-comment-count)
    (var-get comment-counter)
)

;; Get contract admin
(define-read-only (get-admin)
    (var-get contract-admin)
)

;; Check if address is a stakeholder
(define-read-only (check-is-stakeholder (address principal))
    (is-stakeholder address)
)

;; Check if address is an official
(define-read-only (check-is-official (address principal))
    (is-official address)
)

;; Get proposal voting results
(define-read-only (get-voting-results (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                (approval-pct (if (> total-votes u0)
                    (/ (* (get votes-for proposal) u100) total-votes)
                    u0
                ))
            )
            (some {
                votes-for: (get votes-for proposal),
                votes-against: (get votes-against proposal),
                total-votes: total-votes,
                approval-percentage: approval-pct,
                status: (get status proposal)
            })
        )
        none
    )
)

;; Get zone type name
(define-read-only (get-zone-name (zone-type uint))
    (if (is-eq zone-type ZONE-RESIDENTIAL) (some "residential")
        (if (is-eq zone-type ZONE-COMMERCIAL) (some "commercial")
            (if (is-eq zone-type ZONE-INDUSTRIAL) (some "industrial")
                (if (is-eq zone-type ZONE-MIXED-USE) (some "mixed-use")
                    (if (is-eq zone-type ZONE-AGRICULTURAL) (some "agricultural")
                        (if (is-eq zone-type ZONE-RECREATIONAL) (some "recreational")
                            (if (is-eq zone-type ZONE-INSTITUTIONAL) (some "institutional")
                                none
                            )
                        )
                    )
                )
            )
        )
    )
)

;; Check if proposal is in comment period
(define-read-only (is-in-comment-period (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        (and
            (is-eq (get status proposal) STATUS-COMMENT-PERIOD)
            (<= stacks-block-height (get comment-end-block proposal))
        )
        false
    )
)

;; Check if proposal is in voting period
(define-read-only (is-in-voting-period (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        (and
            (is-eq (get status proposal) STATUS-VOTING)
            (<= stacks-block-height (get voting-end-block proposal))
        )
        false
    )
)

;; Get proposal status as string
(define-read-only (get-status-name (status uint))
    (if (is-eq status STATUS-DRAFT) (some "draft")
        (if (is-eq status STATUS-COMMENT-PERIOD) (some "comment-period")
            (if (is-eq status STATUS-VOTING) (some "voting")
                (if (is-eq status STATUS-APPROVED) (some "approved")
                    (if (is-eq status STATUS-REJECTED) (some "rejected")
                        (if (is-eq status STATUS-CANCELLED) (some "cancelled")
                            none
                        )
                    )
                )
            )
        )
    )
)
