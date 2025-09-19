# 🐛💰 Open Bug Bounty Escrow + Proof-of-Fix Verifier

A Stacks smart contract that securely locks bug bounty rewards in escrow until automated tests or designated reviewers confirm that submitted fixes actually work. No more bounty hunters getting paid for broken fixes! 🛡️

## 🌟 Features

- **🔒 Secure Escrow**: Bounty funds locked until fixes are verified
- **👥 Multi-Verifier System**: Require multiple reviewers to confirm fixes
- **⏱️ Time-Based Expiry**: Automatic refunds for unclaimed bounties
- **💎 STX Integration**: Native Stacks token support for bounties
- **🔍 Transparent Tracking**: All submissions and verifications on-chain

## 🚀 Quick Start

### Creating a Bounty

```clarity
(contract-call? .bounty-escrow create-bounty 
    "Fix memory leak in parser" 
    "Parser crashes after processing 1000+ files due to memory leak"
    u1000  ;; expires in 1000 blocks
    (list 'SP123VERIFIER1 'SP456VERIFIER2))  ;; verifiers
```

### Submitting a Fix

```clarity
(contract-call? .bounty-escrow submit-fix 
    u1  ;; bounty ID
    "abc123def456")  ;; git commit hash or fix identifier
```

### Verifying a Fix

```clarity
(contract-call? .bounty-escrow verify-fix 
    u1  ;; bounty ID
    'SP789SUBMITTER)  ;; submitter's address
```

### Claiming Your Reward

```clarity
(contract-call? .bounty-escrow claim-bounty u1)
```

## 📋 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `create-bounty` | 🆕 Create new bounty with escrow | title, description, expiry-blocks, verifiers |
| `fund-bounty` | 💰 Add more STX to existing bounty | bounty-id, amount |
| `submit-fix` | 🔧 Submit a fix for verification | bounty-id, fix-hash |
| `verify-fix` | ✅ Verify a submitted fix (verifiers only) | bounty-id, submitter |
| `claim-bounty` | 🏆 Claim verified bounty reward | bounty-id |
| `refund-expired-bounty` | 🔄 Refund expired bounty to creator | bounty-id |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-bounty` | 📖 Get bounty details | bounty data |
| `get-submission` | 📄 Get submission details | submission data |
| `get-next-bounty-id` | 🔢 Get next available bounty ID | uint |
| `get-contract-balance` | 💳 Get total contract balance | uint |

## 🔐 Security Model

- **Verifier Consensus**: Requires majority of designated verifiers to approve fixes
- **Time Locks**: Bounties expire if not claimed within specified blocks
- **Creator Refunds**: Expired bounties automatically refundable to creators
- **Single Claim**: Each bounty can only be claimed once

## 🏗️ Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## 📊 Usage Examples

### 1. 🎯 Simple Bug Bounty
```clarity
;; Create bounty with 100 STX reward
(contract-call? .bounty-escrow create-bounty 
    "Fix login bug" 
    "Users can't login with special characters in username"
    u500
    (list 'SP1VERIFIER))
```

### 2. 🏢 Enterprise Bounty Program
```clarity
;; High-value bounty with multiple verifiers
(contract-call? .bounty-escrow create-bounty 
    "Security vulnerability patch" 
    "Critical auth bypass needs immediate fix"
    u2000
    (list 'SP1SEC 'SP2TECH 'SP3LEAD 'SP4AUDIT 'SP5QA))
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request
4. Wait for verification ✅

## 📜 License

MIT License - Build awesome things! 🚀

---

Made with ❤️ for the Stacks ecosystem
