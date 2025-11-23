# DonationDAO

A decentralized charitable donation voting protocol built on the Stacks blockchain that enables community-driven cause allocation with transparent fund routing and impact tracking oracles.

## Overview

DonationDAO is a smart contract platform that democratizes charitable giving by allowing communities to vote on which causes receive funding. The protocol combines transparent on-chain voting, direct donation capabilities, and oracle-based impact tracking to ensure accountability and measurable outcomes for charitable initiatives.

## Features

- **Community-Driven Cause Creation**: Any user can propose charitable causes for community consideration
- **Democratic Voting Mechanism**: STX-backed voting rounds where community members vote with their funds
- **Transparent Fund Distribution**: Automatic distribution of pooled funds to winning causes after voting concludes
- **Direct Donation Option**: Users can donate directly to causes outside of voting rounds
- **Impact Tracking System**: Authorized oracles submit verifiable impact reports for funded causes
- **Cause Lifecycle Management**: Active/inactive status control for cause administrators
- **Donation Transparency**: Complete on-chain tracking of all donations by donor and cause
- **Configurable Parameters**: Adjustable voting periods and minimum vote requirements

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity (Version 3)
- **Epoch**: Latest
- **Default Voting Period**: 1,440 blocks (approximately 10 days)
- **Default Minimum Votes**: 10 votes required to finalize a round
- **Currency**: STX (Stacks tokens)

## Architecture

### Core Data Structures

**Causes**
- Charitable causes with name, description, recipient address, and tracking metrics
- Each cause has an active/inactive status controlled by creator or contract owner
- Tracks total funds raised across all donations and voting rounds

**Voting Rounds**
- Time-bound voting periods with start and end blocks
- Aggregates total votes and funding amounts
- Finalization status to prevent double-distribution

**Votes**
- Individual votes backed by STX amounts
- One vote per user per round (ensures fair representation)
- Permanent on-chain record with block height timestamp

**Impact Reports**
- Submitted by authorized oracles
- Contains cause ID, report hash, metrics, and verification status
- Timestamped for chronological tracking

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing and deployment scripts)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd DonationDAO
```

2. Navigate to the contract directory:
```bash
cd DonationDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract compiles:
```bash
clarinet check
```

## Usage Examples

### Creating a Cause

```clarity
(contract-call? .DonationDAO create-cause
    "Clean Water Initiative"
    "Providing clean water access to underserved communities through well construction and filtration systems"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Starting a Voting Round

```clarity
;; Contract owner only
(contract-call? .DonationDAO start-voting-round u0)
```

### Voting for a Cause

```clarity
;; Vote with 1000000 microSTX (1 STX) for cause ID 0 in round 0
(contract-call? .DonationDAO vote-for-cause u0 u0 u1000000)
```

### Finalizing a Voting Round

```clarity
;; Contract owner distributes funds to winning cause (ID 0)
(contract-call? .DonationDAO finalize-round u0 u0)
```

### Direct Donation

```clarity
;; Donate 5000000 microSTX (5 STX) directly to cause ID 0
(contract-call? .DonationDAO donate-to-cause u0 u5000000)
```

### Authorizing an Oracle

```clarity
;; Contract owner authorizes an oracle for impact reporting
(contract-call? .DonationDAO authorize-oracle 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Submitting Impact Report

```clarity
;; Authorized oracle submits impact report
(contract-call? .DonationDAO submit-impact-report
    u0
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
    "Beneficiaries: 500 families, Wells constructed: 3, Water quality: 98% safe")
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

**create-cause**
- **Parameters**: `name` (string-ascii 50), `description` (string-ascii 500), `recipient` (principal)
- **Returns**: Cause ID (uint)
- **Description**: Creates a new charitable cause that can receive donations and participate in voting rounds
- **Access**: Public

**deactivate-cause**
- **Parameters**: `cause-id` (uint)
- **Returns**: Boolean success
- **Description**: Deactivates a cause, preventing new donations and votes
- **Access**: Cause creator or contract owner

**start-voting-round**
- **Parameters**: `round-id` (uint)
- **Returns**: Boolean success
- **Description**: Initiates a new voting round with configured duration
- **Access**: Contract owner only

**set-voting-period**
- **Parameters**: `new-period` (uint)
- **Returns**: Boolean success
- **Description**: Updates the default voting period in blocks
- **Access**: Contract owner only

**set-min-votes-required**
- **Parameters**: `new-min` (uint)
- **Returns**: Boolean success
- **Description**: Updates minimum votes required to finalize a round
- **Access**: Contract owner only

#### Voting Functions

**vote-for-cause**
- **Parameters**: `round-id` (uint), `cause-id` (uint), `amount` (uint)
- **Returns**: Boolean success
- **Description**: Casts a vote for a cause in an active voting round, transferring STX to contract
- **Access**: Public (one vote per user per round)
- **Constraints**: Voting round must be active, cause must be active, user must not have already voted

**finalize-round**
- **Parameters**: `round-id` (uint), `winning-cause-id` (uint)
- **Returns**: Total funds distributed (uint)
- **Description**: Concludes voting round and transfers pooled funds to winning cause
- **Access**: Contract owner only
- **Constraints**: Voting period must be ended, minimum votes must be met, round must not be already finalized

#### Donation Functions

**donate-to-cause**
- **Parameters**: `cause-id` (uint), `amount` (uint)
- **Returns**: Boolean success
- **Description**: Direct donation to a cause outside of voting mechanism
- **Access**: Public
- **Constraints**: Cause must be active, amount must be greater than zero

#### Oracle Functions

**authorize-oracle**
- **Parameters**: `oracle` (principal)
- **Returns**: Boolean success
- **Description**: Grants oracle authorization for impact reporting
- **Access**: Contract owner only

**revoke-oracle**
- **Parameters**: `oracle` (principal)
- **Returns**: Boolean success
- **Description**: Revokes oracle authorization
- **Access**: Contract owner only

**submit-impact-report**
- **Parameters**: `cause-id` (uint), `report-hash` (buff 32), `metrics` (string-ascii 500)
- **Returns**: Report ID (uint)
- **Description**: Submits an impact report for a funded cause
- **Access**: Authorized oracles only
- **Constraints**: Cause must exist

**verify-impact-report**
- **Parameters**: `report-id` (uint)
- **Returns**: Boolean success
- **Description**: Marks an impact report as verified
- **Access**: Contract owner only

### Read-Only Functions

**get-cause**
- **Parameters**: `cause-id` (uint)
- **Returns**: Optional cause details
- **Description**: Retrieves complete information about a specific cause

**get-voting-round**
- **Parameters**: `round-id` (uint)
- **Returns**: Optional voting round details
- **Description**: Retrieves voting round information including timing and totals

**get-vote**
- **Parameters**: `round-id` (uint), `voter` (principal), `cause-id` (uint)
- **Returns**: Optional vote details
- **Description**: Retrieves specific vote information

**get-cause-votes**
- **Parameters**: `round-id` (uint), `cause-id` (uint)
- **Returns**: Optional vote tally (vote count and total amount)
- **Description**: Retrieves aggregated votes for a cause in a round

**has-voted**
- **Parameters**: `round-id` (uint), `voter` (principal)
- **Returns**: Boolean
- **Description**: Checks if a voter has participated in a specific round

**get-impact-report**
- **Parameters**: `report-id` (uint)
- **Returns**: Optional impact report details
- **Description**: Retrieves impact report information

**is-authorized-oracle**
- **Parameters**: `oracle` (principal)
- **Returns**: Boolean
- **Description**: Checks oracle authorization status

**get-donations**
- **Parameters**: `donor` (principal), `cause-id` (uint)
- **Returns**: Total donation amount (uint)
- **Description**: Retrieves total donations from a donor to a specific cause

**get-contract-owner**
- **Returns**: Principal
- **Description**: Returns the contract owner address

**get-voting-period**
- **Returns**: Voting period in blocks (uint)
- **Description**: Returns current voting period configuration

**get-min-votes-required**
- **Returns**: Minimum votes (uint)
- **Description**: Returns minimum votes required to finalize rounds

**get-next-cause-id**
- **Returns**: Next cause ID (uint)
- **Description**: Returns the ID that will be assigned to the next created cause

**get-next-impact-report-id**
- **Returns**: Next report ID (uint)
- **Description**: Returns the ID that will be assigned to the next impact report

## Deployment Guide

### Local Development (Devnet)

1. Start the local development environment:
```bash
clarinet integrate
```

2. Deploy the contract to the local network:
```bash
clarinet deploy --devnet
```

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy to Stacks testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer (Testnet)](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml` with production parameters

2. Thoroughly test all functionality on testnet before mainnet deployment

3. Deploy to Stacks mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify deployment on [Stacks Explorer (Mainnet)](https://explorer.stacks.co/)

5. Initialize the contract:
   - Set appropriate voting period for production
   - Set minimum votes requirement based on expected participation
   - Authorize trusted impact reporting oracles

## Security Considerations

### Access Control

- **Contract Owner Privileges**: The contract owner has elevated permissions including starting voting rounds, finalizing rounds, managing oracles, and updating parameters. Ensure the owner address is securely managed, preferably using a multisig wallet.
- **Cause Creator Rights**: Cause creators can deactivate their own causes but cannot access funds or modify other causes.
- **Oracle Authorization**: Only explicitly authorized oracles can submit impact reports. Regularly audit oracle permissions.

### Voting Security

- **One Vote Per Round**: Each user can only vote once per voting round, preventing vote manipulation.
- **STX-Backed Votes**: Votes require STX commitment, creating a cost barrier to spam and ensuring voter alignment with outcomes.
- **Time-Bound Voting**: Voting rounds have defined start and end blocks, preventing late vote manipulation.

### Fund Security

- **Escrow Pattern**: Voted funds are held in the contract until round finalization, preventing premature withdrawals.
- **Finalization Guards**: Rounds can only be finalized once, after the voting period ends, and with minimum vote requirements met.
- **Direct Transfers**: Direct donations bypass escrow and go immediately to cause recipients, reducing contract custody risk.

### Best Practices

1. **Voting Period Configuration**: Set voting periods long enough for adequate community participation but short enough to maintain engagement.

2. **Minimum Vote Threshold**: Configure minimum votes to ensure legitimate community consensus while not setting the bar too high for smaller communities.

3. **Oracle Management**:
   - Only authorize reputable, trusted oracles
   - Regularly review oracle performance and report quality
   - Maintain multiple independent oracles for cross-verification

4. **Cause Validation**: Review new causes for legitimacy before community voting begins. Consider implementing a cause approval workflow.

5. **Impact Verification**: Contract owner should verify impact reports after reviewing off-chain evidence referenced by report hashes.

6. **Recipient Address Verification**: Always verify cause recipient addresses are correct before finalizing rounds or donations.

## Error Codes

- `u100`: Owner-only function called by non-owner
- `u101`: Resource not found (cause, round, vote, or report)
- `u102`: Resource already exists or operation already completed
- `u103`: Unauthorized action
- `u104`: Invalid amount or insufficient votes
- `u105`: Voting period is closed
- `u106`: Voting period is still active
- `u107`: User has already voted in this round
- `u108`: Insufficient funds for operation
- `u109`: Invalid or unauthorized oracle

## Contributing

Contributions are welcome! Please ensure all changes include:
- Comprehensive testing of new functionality
- Updated documentation reflecting changes
- Security considerations for contract modifications

## License

This project is provided as-is for charitable and educational purposes. Review and audit thoroughly before production use.

## Support

For questions, issues, or feature requests, please open an issue in the repository.

## Acknowledgments

Built on the Stacks blockchain to leverage Bitcoin's security for decentralized charitable giving and transparent impact tracking.