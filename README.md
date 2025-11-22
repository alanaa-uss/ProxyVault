# ProxyVault

A digital proxy voting protocol for corporate governance, enabling annual meeting participation and corporate resolution voting through permissioned token delegation and vote escrow mechanics on the Stacks blockchain.

## Overview

ProxyVault is a Clarity smart contract that implements a secure, transparent voting system for corporate governance. It provides mechanisms for vote delegation, proposal creation, and weighted voting based on escrowed voting power, all within a permissioned environment.

## Features

- **Permissioned Voting System**: Owner-controlled whitelist for authorized voters
- **Vote Escrow Mechanics**: Deposit and withdraw voting power to participate in governance
- **Delegation System**: Delegate voting power to trusted representatives
- **Proposal Management**: Create, vote on, and execute proposals with time-bound voting periods
- **Weighted Voting**: Votes are weighted by deposited voting power (escrow balance)
- **Multiple Vote Types**: Support for "for", "against", and "abstain" votes
- **Transparent Results**: On-chain tracking of all votes and proposal outcomes
- **Double-Vote Prevention**: Each address can only vote once per proposal
- **Delegation Tracking**: Monitor active delegations and delegation counts

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3.0
- **Contract Name**: ProxyVault
- **Version**: 1.0.0
- **Epoch**: Latest

### Data Structures

**Voting Power Map**
- Tracks deposited voting power (escrow balance) for each principal

**Delegations Map**
- One-to-one mapping of delegator to delegate principal
- Prevents duplicate delegations

**Proposals Map**
- Stores proposal metadata including:
  - Proposer address
  - Title (max 256 characters)
  - Description (max 1024 characters)
  - Start and end block heights
  - Vote tallies (for, against, abstain)
  - Execution status

**Proposal Votes Map**
- Records individual votes per proposal
- Tracks vote type and voting power used

**Authorized Voters Map**
- Whitelist of principals permitted to participate

### Error Codes

- `u100` - Owner-only operation
- `u101` - Not authorized
- `u102` - Already voted
- `u103` - Proposal not found
- `u104` - Proposal ended
- `u105` - Proposal still active
- `u106` - Invalid delegation
- `u107` - No voting power
- `u108` - Invalid end block
- `u109` - Delegation already exists

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v16 or later (for testing)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ProxyVault
```

2. Navigate to the contract directory:
```bash
cd ProxyVault_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Authorization Management

**Authorize a voter:**
```clarity
(contract-call? .ProxyVault authorize-voter 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

**Revoke voter authorization:**
```clarity
(contract-call? .ProxyVault revoke-voter 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Voting Power Management

**Deposit voting power:**
```clarity
(contract-call? .ProxyVault deposit-voting-power u1000)
```

**Withdraw voting power:**
```clarity
(contract-call? .ProxyVault withdraw-voting-power u500)
```

**Check voting power:**
```clarity
(contract-call? .ProxyVault get-voting-power 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Delegation

**Delegate voting power:**
```clarity
(contract-call? .ProxyVault delegate-to 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

**Revoke delegation:**
```clarity
(contract-call? .ProxyVault revoke-delegation)
```

**Check delegation status:**
```clarity
(contract-call? .ProxyVault get-delegate 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Proposal Management

**Create a proposal:**
```clarity
(contract-call? .ProxyVault create-proposal
  "Approve Q4 Budget"
  "Proposal to approve the Q4 operational budget of $500,000 for product development and marketing initiatives"
  u1440) ;; Duration in blocks (~10 days)
```

**Cast a vote:**
```clarity
(contract-call? .ProxyVault cast-vote u0 "for")
```

**Get proposal details:**
```clarity
(contract-call? .ProxyVault get-proposal u0)
```

**Get proposal results:**
```clarity
(contract-call? .ProxyVault get-proposal-result u0)
```

**Execute a proposal:**
```clarity
(contract-call? .ProxyVault execute-proposal u0)
```

## Contract Functions Documentation

### Public Functions

#### authorize-voter
**Access**: Owner only

Adds a principal to the authorized voters whitelist.

**Parameters:**
- `voter` (principal): The address to authorize

**Returns**: `(response bool uint)`

#### revoke-voter
**Access**: Owner only

Removes a principal from the authorized voters whitelist.

**Parameters:**
- `voter` (principal): The address to revoke

**Returns**: `(response bool uint)`

#### deposit-voting-power
**Access**: Authorized voters only

Deposits voting power (escrow tokens) to participate in governance.

**Parameters:**
- `amount` (uint): The amount of voting power to deposit

**Returns**: `(response bool uint)`

**Note**: This function updates the voting power balance but does not transfer actual tokens. In production, this should be integrated with a token transfer mechanism.

#### withdraw-voting-power
**Access**: Any principal with sufficient balance

Withdraws previously deposited voting power.

**Parameters:**
- `amount` (uint): The amount of voting power to withdraw

**Returns**: `(response bool uint)`

**Requirements:**
- Caller must have sufficient voting power balance

#### delegate-to
**Access**: Authorized voters only

Delegates voting power to another authorized voter.

**Parameters:**
- `delegate` (principal): The address to delegate voting power to

**Returns**: `(response bool uint)`

**Requirements:**
- Both delegator and delegate must be authorized
- Cannot delegate to self
- Cannot have an existing delegation

**Effect**: When delegated, the delegator's voting power becomes unusable until delegation is revoked.

#### revoke-delegation
**Access**: Current delegators only

Revokes an existing delegation and returns voting power to the delegator.

**Returns**: `(response bool uint)`

**Requirements:**
- Must have an active delegation

#### create-proposal
**Access**: Authorized voters only

Creates a new governance proposal.

**Parameters:**
- `title` (string-ascii 256): Proposal title
- `description` (string-ascii 1024): Detailed proposal description
- `duration-blocks` (uint): Number of blocks the proposal will be active

**Returns**: `(response uint uint)` - The new proposal ID

**Requirements:**
- Duration must be greater than 0

#### cast-vote
**Access**: Authorized voters only

Casts a vote on an active proposal.

**Parameters:**
- `proposal-id` (uint): The proposal to vote on
- `vote-type` (string-ascii 10): Vote type - "for", "against", or "abstain"

**Returns**: `(response bool uint)`

**Requirements:**
- Voter must have voting power (not delegated)
- Proposal must be active (within voting period)
- Voter must not have already voted on this proposal

#### execute-proposal
**Access**: Owner only

Marks a proposal as executed after the voting period ends.

**Parameters:**
- `proposal-id` (uint): The proposal to execute

**Returns**: `(response bool uint)`

**Requirements:**
- Proposal voting period must be ended
- Proposal must not be already executed

### Read-Only Functions

#### is-authorized
Checks if an address is authorized to vote.

**Parameters:**
- `voter` (principal): The address to check

**Returns**: `bool`

#### get-voting-power
Gets the deposited voting power for an address.

**Parameters:**
- `voter` (principal): The address to query

**Returns**: `(response uint uint)`

#### get-effective-voting-power
Gets the effective voting power for an address (returns 0 if delegated).

**Parameters:**
- `voter` (principal): The address to query

**Returns**: `uint`

#### get-delegate
Gets the delegate for a given delegator.

**Parameters:**
- `delegator` (principal): The delegator address

**Returns**: `(response (optional principal) uint)`

#### get-proposal
Retrieves complete proposal details.

**Parameters:**
- `proposal-id` (uint): The proposal ID

**Returns**: `(response (optional {...}) uint)`

#### get-vote
Gets vote details for a specific voter on a proposal.

**Parameters:**
- `proposal-id` (uint): The proposal ID
- `voter` (principal): The voter address

**Returns**: `(response (optional {vote-type: string-ascii, power: uint}) uint)`

#### has-voted
Checks if a voter has voted on a specific proposal.

**Parameters:**
- `proposal-id` (uint): The proposal ID
- `voter` (principal): The voter address

**Returns**: `(response bool uint)`

#### get-proposal-nonce
Gets the current proposal counter (next proposal ID).

**Returns**: `(response uint uint)`

#### get-proposal-result
Calculates and returns aggregated voting results for a proposal.

**Parameters:**
- `proposal-id` (uint): The proposal ID

**Returns**: `(response {...} uint)` with fields:
- `votes-for`: Total votes in favor
- `votes-against`: Total votes against
- `votes-abstain`: Total abstain votes
- `total-votes`: Sum of all votes
- `passed`: Boolean indicating if proposal passed (for > against)

## Deployment Guide

### Local Deployment (Devnet)

1. Start the local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .ProxyVault ...)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Thoroughly test on testnet before mainnet deployment

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

6. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Access Control
- Contract owner has privileged access to authorize/revoke voters and execute proposals
- Only whitelisted addresses can participate in voting and delegation
- Ensure proper key management for the contract owner account

### Voting Mechanics
- Each address can only vote once per proposal to prevent double voting
- Delegated voting power cannot be used until delegation is revoked
- Votes cannot be changed once cast

### Important Considerations

1. **Token Integration**: The current implementation tracks voting power through deposit/withdraw functions but does not handle actual token transfers. In a production environment, integrate with an SIP-010 token contract for real token escrow.

2. **Delegation Chain**: The contract does not support delegation chains (A delegates to B who delegates to C). Delegations are single-level only.

3. **Voting Power Withdrawal**: Users can withdraw voting power even during active proposals, but they cannot vote if they have insufficient power. Consider adding locks during active votes if needed.

4. **Proposal Execution**: The execute-proposal function only marks proposals as executed. Implement actual proposal execution logic in your governance system.

5. **Time-based Voting**: Voting periods are measured in blocks, not wall-clock time. On Stacks, blocks are mined approximately every 10 minutes.

6. **Gas Optimization**: Large-scale voting may incur significant transaction fees. Consider batch operations or off-chain voting with on-chain verification for very large organizations.

7. **Upgradability**: This contract is immutable once deployed. Plan for potential upgrades through a contract migration strategy if needed.

### Audit Recommendations

Before production use, consider:
- Professional security audit of the smart contract
- Comprehensive unit and integration testing
- Stress testing with high transaction volumes
- Review of delegation and voting edge cases
- Testing of block height timing mechanisms

## License

Review the license file in the repository for usage terms.

## Contributing

Contributions are welcome. Please submit pull requests with:
- Clear description of changes
- Test coverage for new features
- Documentation updates

## Support

For questions and support:
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Join the Stacks community: https://discord.gg/stacks
- Review contract source code in `ProxyVault_contract/contracts/ProxyVault.clar`
