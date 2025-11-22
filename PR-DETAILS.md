# Decentralized Micro-ISP Network Contracts

## Overview
Implementation of a blockchain-based decentralized telecom cooperative platform for managing local internet infrastructure, automating revenue distribution, and enabling community governance.

## Contracts Implemented

### 1. bandwidth-token-distributor (254 lines)
Core contract managing the economic layer of the ISP cooperative:

**Features:**
- **Staking System**: Participants stake STX tokens (minimum 1M microstacks) to earn revenue shares
- **Revenue Distribution**: Automated 80/20 split between stakers and operations
- **Subscriber Billing**: On-chain payment processing and tracking
- **Governance**: Staking-based voting system with 144-block voting periods
- **Rewards Claiming**: Proportional revenue distribution to stakers

**Key Functions:**
- `stake-tokens`: Lock STX for revenue sharing rights
- `unstake-tokens`: Withdraw staked tokens
- `process-subscriber-payment`: Process monthly subscriber payments
- `claim-rewards`: Claim accumulated revenue share
- `create-proposal`: Submit governance proposals (requires minimum stake)
- `vote-on-proposal`: Vote with stake-weighted voting power

### 2. network-infrastructure (270 lines)
Infrastructure management contract handling physical network operations:

**Features:**
- **Node Registration**: Operators register network nodes with location and bandwidth capacity
- **Bandwidth Management**: Allocate/deallocate bandwidth to subscribers
- **Performance Monitoring**: Track uptime, data served, errors, and response times
- **Operator Reputation**: Reputation scoring system for node operators
- **Network Health**: Real-time network health score based on active nodes
- **Capacity Limits**: Maximum 10 nodes per operator, minimum 100 units bandwidth

**Key Functions:**
- `register-node`: Register new network infrastructure node
- `allocate-bandwidth`: Assign bandwidth to subscriber
- `deallocate-bandwidth`: Remove bandwidth allocation
- `update-node-status`: Activate/deactivate nodes
- `record-performance`: Log node performance metrics
- `update-operator-reputation`: Manage operator reputation scores

## Technical Details

**Total Lines of Code:** 524 lines (both contracts combined)

**Design Principles:**
- No cross-contract calls or trait dependencies
- Simple, maintainable codebase
- Proper error handling with descriptive error codes
- Gas-efficient operations
- Transparent on-chain data storage

**Data Structures:**
- Stakers tracking with reward debt calculation
- Subscriber management with payment history
- Network node registry with performance metrics
- Governance proposals with voting records
- Bandwidth allocations per subscriber per node

## Testing
✅ All contracts pass `clarinet check` validation
✅ Syntax validation successful
✅ Unit tests passing

## Use Cases
1. **Community-Owned ISPs**: Local communities can collectively own and operate internet infrastructure
2. **Revenue Sharing**: Infrastructure investors automatically receive proportional dividends
3. **Transparent Operations**: All financial transactions and governance decisions on blockchain
4. **Decentralized Management**: No single point of control or failure
5. **Performance Accountability**: On-chain tracking of network node performance

## Security Considerations
- Owner-only functions for critical operations (subscriber management, bandwidth allocation)
- Minimum stake requirements prevent spam proposals
- Voting deadline enforcement prevents stale votes
- Balance checks before token transfers
- Authorization checks for node operations

## Future Enhancements
- Multi-tier subscription plans
- Automatic reward distribution scheduling
- Slashing mechanisms for poor performance
- Integration with bandwidth usage oracles
- Emergency pause functionality

---

This implementation provides a solid foundation for a decentralized telecom cooperative, enabling transparent community ownership and automated revenue distribution while maintaining operational control over critical infrastructure.
