# ZoneVote

Municipal governance smart contract for zoning decisions and urban development approvals on the Stacks blockchain. Features public comment periods, transparent voting on land-use changes, proposal lifecycle management, and stakeholder participation tracking.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

ZoneVote is a Clarity smart contract designed to bring transparency and accountability to municipal zoning decisions. It enables communities to participate in land-use planning through a structured process of proposal creation, public comment periods, and stakeholder voting.

The contract supports various stakeholder types including property owners, residents, and businesses, each with configurable voting power. Municipal officials can manage proposals through their lifecycle while ensuring all decisions are recorded immutably on the blockchain.

## Features

### Proposal Lifecycle Management
- **Draft Phase**: Create proposals with detailed information about zoning changes
- **Comment Period**: Public comment collection with sentiment tracking
- **Voting Phase**: Stakeholder voting with weighted voting power
- **Finalization**: Automatic approval/rejection based on configurable thresholds

### Stakeholder Management
- Self-registration for community members
- Ward-based organization
- Configurable voting power per stakeholder
- Active/inactive status tracking

### Zone Type Support
Seven distinct zone classifications:
- Residential
- Commercial
- Industrial
- Mixed-Use
- Agricultural
- Recreational
- Institutional

### Public Comment System
- Comments linked to proposals
- Sentiment tracking (support, oppose, neutral)
- Stakeholder identification on comments
- Comment indexing per proposal

### Voting Mechanism
- Weighted voting based on stakeholder voting power
- Double-vote prevention
- Configurable approval threshold (default: 60%)
- Transparent vote tallying

### Administrative Controls
- Municipal official management
- Role and department tracking
- Admin transfer capability
- Proposal cancellation controls

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Clarity Version | 3 |
| Default Comment Period | 1008 blocks (~7 days) |
| Default Voting Period | 1008 blocks (~7 days) |
| Minimum Comment Period | 144 blocks (~1 day) |
| Minimum Voting Period | 144 blocks (~1 day) |
| Approval Threshold | 60% |
| Minimum Participation | 10% |

### Proposal Status Codes

| Code | Status |
|------|--------|
| 0 | Draft |
| 1 | Comment Period |
| 2 | Voting |
| 3 | Approved |
| 4 | Rejected |
| 5 | Cancelled |

### Zone Type Codes

| Code | Zone Type |
|------|-----------|
| 1 | Residential |
| 2 | Commercial |
| 3 | Industrial |
| 4 | Mixed-Use |
| 5 | Agricultural |
| 6 | Recreational |
| 7 | Institutional |

### Error Codes

| Code | Error |
|------|-------|
| u100 | Not Authorized |
| u101 | Proposal Not Found |
| u102 | Proposal Not Active |
| u103 | Comment Period Closed |
| u104 | Voting Not Open |
| u105 | Already Voted |
| u106 | Invalid Zone Type |
| u107 | Invalid Proposal Data |
| u108 | Comment Not Found |
| u109 | Voting Still Open |
| u110 | Already Finalized |
| u111 | Invalid Duration |
| u112 | Not Stakeholder |
| u113 | Already Registered |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (optional, for testing utilities)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/ZoneVote.git
cd ZoneVote
```

2. Navigate to the contract directory:
```bash
cd ZoneVote_contract
```

3. Check the contract syntax:
```bash
clarinet check
```

4. Run the Clarinet console for interactive testing:
```bash
clarinet console
```

## Usage Examples

### Register as a Stakeholder

```clarity
;; Register as a property owner in ward 5
(contract-call? .ZoneVote register-stakeholder "property-owner" u5)
```

### Create a Zoning Proposal

```clarity
;; Create a proposal to rezone from residential to commercial
(contract-call? .ZoneVote create-proposal
    "Downtown Revitalization - Block 42"
    "Proposal to rezone the vacant lot at 123 Main St from residential to commercial to allow for mixed retail and office development."
    "123 Main Street, Block 42, Lot 15"
    u1  ;; current zone: residential
    u2  ;; proposed zone: commercial
    u1008  ;; comment period: 7 days
    u1008  ;; voting period: 7 days
)
```

### Open Comment Period

```clarity
;; Open comment period for proposal 1 with 7-day duration
(contract-call? .ZoneVote open-comment-period u1 u1008)
```

### Submit a Public Comment

```clarity
;; Submit a comment supporting the proposal
(contract-call? .ZoneVote submit-comment
    u1
    "This rezoning would bring needed economic development to our neighborhood. I support this change."
    "support"
)
```

### Open Voting Period

```clarity
;; Open voting for proposal 1 (officials only)
(contract-call? .ZoneVote open-voting u1 u1008)
```

### Cast a Vote

```clarity
;; Vote in favor of proposal 1
(contract-call? .ZoneVote cast-vote u1 true)

;; Vote against proposal 1
(contract-call? .ZoneVote cast-vote u1 false)
```

### Finalize a Proposal

```clarity
;; Finalize proposal 1 after voting ends
(contract-call? .ZoneVote finalize-proposal u1)
```

### Query Proposal Information

```clarity
;; Get proposal details
(contract-call? .ZoneVote get-proposal u1)

;; Get voting results
(contract-call? .ZoneVote get-voting-results u1)

;; Check if in voting period
(contract-call? .ZoneVote is-in-voting-period u1)
```

## Contract Functions

### Public Functions

#### Stakeholder Management

| Function | Description | Access |
|----------|-------------|--------|
| `register-stakeholder` | Register as a community stakeholder | Anyone |
| `update-voting-power` | Update a stakeholder's voting power | Admin |

#### Official Management

| Function | Description | Access |
|----------|-------------|--------|
| `add-official` | Add a municipal official | Admin |
| `remove-official` | Deactivate an official | Admin |

#### Proposal Management

| Function | Description | Access |
|----------|-------------|--------|
| `create-proposal` | Create a new zoning proposal | Stakeholder/Official/Admin |
| `open-comment-period` | Start the public comment phase | Proposer/Official/Admin |
| `submit-comment` | Submit a comment on a proposal | Anyone (during comment period) |
| `open-voting` | Start the voting phase | Official/Admin |
| `cast-vote` | Cast a vote on a proposal | Stakeholder |
| `finalize-proposal` | Finalize and determine outcome | Official/Admin |
| `cancel-proposal` | Cancel an active proposal | Proposer/Admin |

#### Administrative

| Function | Description | Access |
|----------|-------------|--------|
| `transfer-admin` | Transfer admin rights | Admin |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-proposal` | Get proposal details by ID |
| `get-stakeholder` | Get stakeholder information |
| `get-official` | Get official information |
| `get-vote` | Get a specific vote record |
| `get-comment` | Get comment by ID |
| `get-proposal-comment` | Get comment ID by proposal and index |
| `get-proposal-count` | Get total number of proposals |
| `get-stakeholder-count` | Get total registered stakeholders |
| `get-comment-count` | Get total comment count |
| `get-admin` | Get current admin address |
| `check-is-stakeholder` | Check if address is stakeholder |
| `check-is-official` | Check if address is official |
| `get-voting-results` | Get detailed voting results |
| `get-zone-name` | Get zone type name string |
| `get-effective-status` | Get computed proposal status |
| `is-in-comment-period` | Check if proposal accepts comments |
| `is-in-voting-period` | Check if proposal accepts votes |
| `get-status-name` | Get status name string |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:
```toml
[network]
name = "testnet"
deployment_fee_rate = 10
```

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Configure mainnet settings in Clarinet.toml
3. Deploy with appropriate fee settings:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Setup

After deployment, the deploying address becomes the contract admin. Perform initial setup:

1. Add municipal officials:
```clarity
(contract-call? .ZoneVote add-official 'SP... "Planning Director" "Planning Department")
```

2. Officials and stakeholders can then register and begin creating proposals.

## Security Notes

### Access Control
- The contract implements role-based access control with three tiers: Admin, Officials, and Stakeholders
- Admin privileges should be transferred to a multisig or DAO for production use
- Officials can only be added/removed by the admin

### Voting Integrity
- Each stakeholder can only vote once per proposal
- Votes cannot be changed after submission
- Voting power is recorded at the time of voting

### Time-Based Constraints
- Comment and voting periods are enforced through block height checks
- Minimum durations prevent manipulation through extremely short windows
- Proposals cannot be modified after leaving draft status

### Data Validation
- Zone types are validated against predefined constants
- Empty titles/comments are rejected
- All principal-based lookups use proper option handling

### Recommendations for Production
1. **Admin Transfer**: Transfer admin to a multisig wallet after initial setup
2. **Official Verification**: Implement off-chain KYC for official appointments
3. **Monitoring**: Set up event monitoring for proposal state changes
4. **Audit**: Conduct a professional security audit before mainnet deployment
5. **Gradual Rollout**: Test with non-binding proposals before critical decisions

### Known Limitations
- Comments and votes cannot be edited or deleted once submitted
- Stakeholder registration is open; consider adding verification for production
- Voting power updates take effect immediately and apply to active proposals

## Project Structure

```
ZoneVote/
├── README.md
└── ZoneVote_contract/
    ├── Clarinet.toml
    ├── contracts/
    │   └── ZoneVote.clar
    └── tests/
```

## License

This project is open source. Please review the license file for terms of use.

---

For questions or contributions, please open an issue or submit a pull request.
