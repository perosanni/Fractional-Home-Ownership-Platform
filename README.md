# Fractional Home Ownership Platform

A decentralized smart contract built on Stacks blockchain enabling fractional ownership of real estate properties through tokenized shares.

## Overview

This Clarity smart contract allows property owners to fractionalize their real estate assets into tradeable shares, enabling multiple investors to own portions of high-value properties. It includes a complete marketplace for primary and secondary share trading, plus automated revenue distribution.

## Key Features

### 🏠 Property Management
- **Create Properties**: List properties with custom share structures and pricing
- **Flexible Configuration**: Set total value, number of shares, and price per share
- **Active/Inactive Status**: Control property trading availability

### 💰 Share Trading
- **Primary Market**: Purchase shares directly from property owners
- **Secondary Market**: List and trade shares peer-to-peer
- **Instant Settlement**: Automatic STX transfers and ownership updates
- **Cancel Listings**: Remove shares from sale at any time

### 📊 Revenue Distribution
- **Proportional Payouts**: Revenue distributed based on share ownership percentage
- **Claim System**: Shareholders claim their accumulated earnings on-demand
- **Transparent Tracking**: Full audit trail of revenue and claims

### 🛡️ Security Features
- Authorization checks on all sensitive operations
- Input validation (prices, shares, balances)
- Safe arithmetic operations
- Failed transaction rollback protection

## Contract Functions

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-property` | Retrieve property details by ID |
| `get-ownership` | Get shares owned by address for a property |
| `get-share-listing` | View active listings for secondary market |
| `get-property-revenue` | Check total and distributed revenue |
| `get-unclaimed-revenue` | Calculate claimable earnings for an owner |
| `get-platform-fee` | Current platform fee percentage |

### Public Functions

#### Property Operations
```clarity
(create-property address total-value total-shares price-per-share)
```
Creates a new fractional property listing.

```clarity
(toggle-property-status property-id)
```
Enable/disable trading for a property (owner only).

#### Share Trading
```clarity
(purchase-shares property-id shares)
```
Buy shares from the primary market (property owner).

```clarity
(list-shares-for-sale property-id shares price-per-share)
```
List owned shares for sale on secondary market.

```clarity
(buy-listed-shares property-id seller shares)
```
Purchase shares from another owner's listing.

```clarity
(cancel-listing property-id)
```
Remove your shares from the marketplace.

#### Revenue Management
```clarity
(distribute-revenue property-id amount)
```
Property owner distributes rental/revenue to shareholders.

```clarity
(claim-revenue property-id)
```
Shareholders withdraw their accumulated earnings.

#### Platform Administration
```clarity
(update-platform-fee new-fee)
```
Contract owner adjusts platform fee (max 10%).

## Fee Structure

- **Platform Fee**: 2.5% (250 basis points) on all transactions
- Applied to primary purchases and secondary market trades
- Fees collected by contract owner
- Adjustable up to 10% maximum

## Data Structures

### Property Record
```clarity
{
  owner: principal,
  address: string-ascii,
  total-value: uint,
  total-shares: uint,
  available-shares: uint,
  price-per-share: uint,
  is-active: bool,
  created-at: uint
}
```

### Ownership Record
```clarity
{
  shares: uint,
  purchased-at: uint
}
```

### Share Listing
```clarity
{
  shares: uint,
  price-per-share: uint,
  is-active: bool
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Unauthorized: Owner-only function |
| u101 | `err-not-found` | Resource not found |
| u102 | `err-unauthorized` | Insufficient permissions |
| u103 | `err-insufficient-funds` | Insufficient balance/shares |
| u104 | `err-already-exists` | Resource already exists |
| u105 | `err-invalid-percentage` | Invalid percentage value |
| u106 | `err-property-inactive` | Property trading disabled |
| u107 | `err-transfer-failed` | STX transfer failed |
| u108 | `err-no-shares` | Zero shares specified |
| u109 | `err-invalid-price` | Invalid price value |
| u110 | `err-sale-not-active` | Listing not active |

## Usage Example

### Creating a Property
```clarity
;; List a $500,000 property with 1000 shares at 500 STX each
(contract-call? .fractional-home create-property 
  "123 Main St, Lagos" 
  u500000000000 
  u1000 
  u500000000)
```

### Buying Shares
```clarity
;; Purchase 10 shares of property #1
(contract-call? .fractional-home purchase-shares u1 u10)
```

### Listing Shares for Sale
```clarity
;; Sell 5 shares at 550 STX each
(contract-call? .fractional-home list-shares-for-sale u1 u5 u550000000)
```

### Claiming Revenue
```clarity
;; Withdraw accumulated earnings from property #1
(contract-call? .fractional-home claim-revenue u1)
```

## Security Considerations

1. **Ownership Verification**: All transfers verify sufficient share ownership
2. **Active Status Checks**: Trading blocked on inactive properties
3. **Safe Math**: No overflow/underflow vulnerabilities
4. **Access Control**: Role-based permissions (owner, shareholders)
5. **STX Transfer Safety**: Failed transfers trigger transaction rollback

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer becomes platform owner
3. Platform fee defaults to 2.5%
4. Property nonce starts at 0

## Development Status

✅ Production-ready  
✅ All error handling implemented  
✅ Type-safe operations  
✅ Gas optimized (under 300 lines)  

