## Overview

SaveProof is a decentralized savings commitment verification system built on the Stacks blockchain using Clarity smart contracts. The system allows users to create savings goals, commit funds to these goals, and provide cryptographic proof of their savings commitment.

## Features

### Core Functionality
- **Savings Goal Creation**: Users can create personalized savings goals with target amounts and deadlines
- **Commitment Verification**: Cryptographic proof of savings commitment through blockchain transactions
- **Progress Tracking**: Real-time monitoring of savings progress toward goals
- **Milestone Rewards**: Automated reward distribution for achieving savings milestones
- **Emergency Withdrawal**: Controlled access to committed funds with penalties for early withdrawal

### Smart Contract Capabilities
- **Goal Management**: Create, update, and track multiple savings goals per user
- **Deposit Handling**: Secure deposit and withdrawal mechanisms with proper validation
- **Reward System**: Automatic calculation and distribution of milestone-based rewards
- **Penalty System**: Fair penalty calculation for early withdrawals to encourage commitment
- **Goal Statistics**: Comprehensive tracking of goal completion rates and user performance

## How It Works

1. **Goal Creation**: Users create a savings goal by specifying:
   - Target amount to save
   - Goal deadline
   - Optional milestone checkpoints
   - Commitment level (affects penalty rates)

2. **Deposit Process**: Users deposit STX tokens toward their goals:
   - Funds are locked in the smart contract
   - Progress is automatically tracked
   - Milestones trigger reward calculations

3. **Proof Generation**: The system provides cryptographic proof of savings:
   - Blockchain-based transaction history
   - Verifiable commitment timestamps
   - Progress verification for third parties

4. **Goal Completion**: When goals are achieved:
   - Original funds plus rewards are released
   - Completion certificates are generated
   - User reputation scores are updated

5. **Emergency Access**: If early withdrawal is needed:
   - Calculated penalties are applied
   - Remaining funds are released
   - Goal status is updated accordingly

## Smart Contract Architecture

The SaveProof contract includes:

### Data Structures
- **Savings Goals**: Core goal information and tracking
- **User Profiles**: Reputation and historical performance
- **Deposit Records**: Detailed transaction history
- **Milestone Tracking**: Progress checkpoints and rewards

### Core Functions
- `create-savings-goal`: Initialize a new savings goal
- `deposit-to-goal`: Add funds to an existing goal
- `withdraw-from-goal`: Emergency withdrawal with penalties
- `complete-goal`: Finalize achieved goals and distribute rewards
- `get-goal-proof`: Generate cryptographic proof of savings commitment

### Administrative Functions
- Goal validation and management
- Reward pool administration
- System parameter updates

## Installation & Setup

### Prerequisites
- Clarinet CLI installed
- Stacks wallet configured
- Node.js for testing

### Development Setup
```bash
# Clone the repository
git clone <repository-url>
cd SaveProof

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to local devnet
clarinet integrate
```

## Usage Examples

### Creating a Savings Goal
```clarity
;; Create a 6-month savings goal for 1000 STX
(contract-call? .save-proof create-savings-goal 
  u1000000000  ;; 1000 STX in micro-STX
  u15552000    ;; 6 months in blocks
  "Emergency Fund Goal")
```

### Making a Deposit
```clarity
;; Deposit 100 STX to goal #1
(contract-call? .save-proof deposit-to-goal u1 u100000000)
```

### Checking Progress
```clarity
;; Get goal information and progress
(contract-call? .save-proof get-goal-info u1)
```

## Contract Parameters

- **Minimum Goal Amount**: 10 STX
- **Maximum Goal Duration**: 2 years (1,051,200 blocks)
- **Early Withdrawal Penalty**: 5-15% based on time remaining
- **Milestone Reward Rate**: 1-3% based on achievement speed
- **Maximum Goals per User**: 10 active goals

## Security Features

- **Reentrancy Protection**: Secure fund handling with proper state management
- **Access Control**: User-specific goal management and withdrawal permissions
- **Input Validation**: Comprehensive parameter checking and sanitization
- **Fund Safety**: Multiple validation layers for deposit and withdrawal operations

## Testing

The contract includes comprehensive tests covering:
- Goal creation and validation
- Deposit and withdrawal scenarios
- Penalty calculations
- Reward distributions
- Edge cases and error conditions

Run tests with:
```bash
clarinet test
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions, issues, or contributions:
- Create an issue in the repository
- Contact the development team
- Check the documentation for additional guidance

---

**SaveProof** - Building trust in digital savings through blockchain verification.