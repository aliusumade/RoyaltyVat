# RoyaltyVat - NFT Royalty Distribution Smart Contract

A Clarity smart contract for the Stacks blockchain that enables automated royalty distribution to multiple stakeholders. Perfect for NFT projects, creator collaborations, and any project requiring transparent, immutable revenue sharing.

## Overview

RoyaltyVat allows project founders to create royalty distribution vaults with multiple stakeholders, each receiving a predetermined percentage of incoming payments. The contract handles all payment calculations and distributions automatically, ensuring transparent and trustless royalty management.

## Features

- **Multi-Stakeholder Support**: Distribute royalties to up to 20 stakeholders per vault
- **Percentage-Based Distribution**: Define exact share percentages (basis points) for each stakeholder
- **Automated Payments**: Royalties are automatically calculated and distributed
- **Vault Management**: Founders can enable/disable vaults and modify stakeholder shares
- **Transparent Tracking**: All earnings are tracked on-chain for complete transparency
- **Multiple Vaults**: Founders can create and manage multiple royalty vaults

## Contract Architecture

### Data Structures

#### Royalty Vaults
Each vault contains:
- `founder`: The principal who created the vault
- `project-name`: ASCII string identifier (max 50 characters)
- `enabled`: Boolean status flag

#### Stakeholders
Each stakeholder record includes:
- `share`: Percentage ownership in basis points (0-10000, where 10000 = 100%)
- `total-earned`: Cumulative STX earned through the vault

### Key Concepts

**Basis Points**: Shares are defined in basis points where 10000 = 100%. This allows for precise percentage allocation:
- 5000 = 50%
- 2500 = 25%
- 100 = 1%
- 1 = 0.01%

## Public Functions

### `establish-vault`

Creates a new royalty distribution vault.

```clarity
(establish-vault 
  (project-name (string-ascii 50))
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
```

**Parameters**:
- `project-name`: Descriptive name for the vault
- `stakeholders`: List of stakeholder records with principals and share percentages

**Requirements**:
- Stakeholder list cannot be empty
- Total shares must equal exactly 10000 (100%)
- Each stakeholder must have a valid principal address

**Returns**: `(ok vault-id)` with the new vault's ID

**Example**:
```clarity
(establish-vault 
  "CryptoArt Collection"
  (list
    { stakeholder: 'ST1..., share: u5000 }  ;; Artist - 50%
    { stakeholder: 'ST2..., share: u3000 }  ;; Developer - 30%
    { stakeholder: 'ST3..., share: u2000 }  ;; Marketing - 20%
  )
)
```

### `process-royalty-payment`

Distributes the sender's entire STX balance to vault stakeholders.

```clarity
(process-royalty-payment
  (vault-id uint)
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
```

**Parameters**:
- `vault-id`: ID of the target vault
- `stakeholders`: Complete list of stakeholders (must match vault configuration)

**Requirements**:
- Vault must exist and be enabled
- Sender must have a positive STX balance
- Stakeholder shares must total 10000

**Note**: This function uses the entire sender balance, which may not be ideal for all use cases.

### `process-royalty-payment-fixed`

Distributes a specified amount of STX to vault stakeholders.

```clarity
(process-royalty-payment-fixed
  (vault-id uint)
  (payment-amount uint)
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
```

**Parameters**:
- `vault-id`: ID of the target vault
- `payment-amount`: Exact amount of STX (in microSTX) to distribute
- `stakeholders`: Complete list of stakeholders

**Requirements**:
- Vault must exist and be enabled
- Payment amount must be greater than 0
- Sender must have sufficient balance
- Stakeholder shares must total 10000

**Example**:
```clarity
(process-royalty-payment-fixed 
  u0 
  u1000000  ;; 1 STX = 1,000,000 microSTX
  (list
    { stakeholder: 'ST1..., share: u5000 }
    { stakeholder: 'ST2..., share: u3000 }
    { stakeholder: 'ST3..., share: u2000 }
  )
)
```

### `toggle-vault-status`

Enables or disables a vault (founder only).

```clarity
(toggle-vault-status (vault-id uint))
```

**Parameters**:
- `vault-id`: ID of the vault to toggle

**Authorization**: Only the vault founder can call this function

### `modify-stakeholder-share`

Updates a stakeholder's share percentage (founder only).

```clarity
(modify-stakeholder-share
  (vault-id uint)
  (stakeholder principal)
  (updated-share uint)
)
```

**Parameters**:
- `vault-id`: ID of the vault
- `stakeholder`: Principal address of the stakeholder
- `updated-share`: New share percentage in basis points

**Requirements**:
- Only vault founder can modify shares
- Updated share must be ≤ 10000

**Important**: This function does NOT validate that total shares still equal 10000. After modification, the founder must ensure all stakeholder shares total 100% before processing payments.

## Read-Only Functions

### `fetch-vault`
Returns vault details for a given vault ID.

```clarity
(fetch-vault (vault-id uint))
```

### `fetch-stakeholder-data`
Returns a stakeholder's share and total earnings for a specific vault.

```clarity
(fetch-stakeholder-data (vault-id uint) (stakeholder principal))
```

### `fetch-founder-vault`
Returns the vault ID at a specific index for a founder.

```clarity
(fetch-founder-vault (founder principal) (vault-index uint))
```

### `fetch-founder-vault-total`
Returns the total number of vaults created by a founder.

```clarity
(fetch-founder-vault-total (founder principal))
```

### `fetch-vault-counter`
Returns the total number of vaults created (next vault ID).

```clarity
(fetch-vault-counter)
```

### `compute-payout`
Calculates the payout amount for a given payment and share percentage.

```clarity
(compute-payout (payment-amount uint) (share-percentage uint))
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u200 | `err-admin-only` | Action requires admin privileges |
| u201 | `err-vault-not-found` | Vault doesn't exist or is disabled |
| u202 | `err-vault-exists` | Vault already exists |
| u203 | `err-invalid-share` | Share percentages don't total 100% |
| u204 | `err-invalid-stakeholders` | Invalid stakeholder configuration |
| u205 | `err-not-authorized` | Caller not authorized for this action |
| u206 | `err-insufficient-funds` | Insufficient balance for payment |
| u207 | `err-payment-failed` | Payment transfer failed |
| u208 | `err-invalid-payment` | Payment amount invalid or zero |

## Usage Examples

### Creating a New Vault

```clarity
;; Create a vault for an NFT collection with 3 stakeholders
(contract-call? .royalty-vault establish-vault 
  "Genesis Collection"
  (list
    { stakeholder: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, share: u5000 }
    { stakeholder: 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG, share: u3000 }
    { stakeholder: 'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC, share: u2000 }
  )
)
;; Returns: (ok u0)  ;; First vault has ID 0
```

### Processing a Royalty Payment

```clarity
;; Distribute 10 STX in royalties
(contract-call? .royalty-vault process-royalty-payment-fixed
  u0  ;; Vault ID
  u10000000  ;; 10 STX (10,000,000 microSTX)
  (list
    { stakeholder: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, share: u5000 }  ;; Gets 5 STX
    { stakeholder: 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG, share: u3000 }  ;; Gets 3 STX
    { stakeholder: 'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC, share: u2000 }  ;; Gets 2 STX
  )
)
```

### Querying Stakeholder Earnings

```clarity
;; Check how much a stakeholder has earned
(contract-call? .royalty-vault fetch-stakeholder-data 
  u0 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
;; Returns: (some { share: u5000, total-earned: u5000000 })
```

## Security Considerations

### Share Validation
- Always verify that shares total exactly 10000 before creating vaults or processing payments
- The contract validates this automatically, but manual verification is recommended

### Founder Privileges
- Founders have significant control over their vaults
- Founders can disable vaults and modify shares
- Choose stakeholders and founders carefully

### Payment Processing
- Prefer `process-royalty-payment-fixed` over `process-royalty-payment` for better control
- Always verify sufficient balance before initiating payments
- Failed individual transfers don't revert the entire transaction

### Share Modification
- Modifying individual shares doesn't validate total share percentages
- After modification, ensure all shares still total 10000 before processing payments
- Consider disabling the vault before making share adjustments

## Deployment

1. Deploy the contract to Stacks blockchain (mainnet or testnet)
2. The deployer becomes the `contract-admin`
3. Vault counter starts at 0

## Integration Guide

### For NFT Marketplaces

Integrate RoyaltyVault to automatically distribute marketplace fees:

```clarity
;; In your marketplace contract
(define-public (complete-sale (nft-id uint) (price uint) (vault-id uint))
  (begin
    ;; Transfer NFT and payment
    ;; ...
    
    ;; Calculate and send royalty (e.g., 5% of sale price)
    (let ((royalty-amount (/ (* price u500) u10000)))
      (contract-call? .royalty-vault process-royalty-payment-fixed
        vault-id
        royalty-amount
        stakeholder-list
      )
    )
  )
)
```

### For DeFi Applications

Use vaults for protocol revenue sharing:

```clarity
;; Distribute protocol fees
(define-public (distribute-fees (vault-id uint) (fee-amount uint))
  (contract-call? .royalty-vault process-royalty-payment-fixed
    vault-id
    fee-amount
    protocol-stakeholders
  )
)
```

## Best Practices

1. **Document Stakeholder Lists**: Keep off-chain records of stakeholder configurations
2. **Use Fixed Payments**: Prefer `process-royalty-payment-fixed` for predictable distributions
3. **Validate Before Payment**: Always check vault status and stakeholder data before payments
4. **Monitor Earnings**: Regularly query `fetch-stakeholder-data` to track distributions
5. **Test Thoroughly**: Use testnet extensively before mainnet deployment
6. **Consider Upgradability**: This contract is immutable once deployed

## Limitations

- Maximum 20 stakeholders per vault
- Share percentages must total exactly 10000 (no tolerance)
- Individual share modifications don't auto-rebalance other stakeholders
- No built-in refund mechanism
- No payment history tracking (only total earned)