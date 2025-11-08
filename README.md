# Travel Review Incentives Smart Contract

A decentralized platform that incentivizes authentic travel reviews with token rewards. Built on Stacks blockchain using Clarity smart contract language.

## Overview

This contract enables travelers to submit reviews for venues (hotels, restaurants, attractions) and earn token rewards. The system includes verification mechanisms, community voting, and moderation features to ensure review quality.

## Features

### 🏨 Venue Management
- Add new travel venues with name and location
- Track total reviews and average ratings per venue
- Activate/deactivate venues for quality control

### ✍️ Review System
- Submit reviews with 1-5 star ratings and content hash
- One review per user per venue (prevents spam)
- Automatic timestamp tracking using block height
- Store content hash (IPFS/Arweave) for off-chain content

### 💰 Reward Structure
- **100 tokens** - Base reward for submitting a review
- **50 tokens** - Bonus for verified reviews (by moderators)
- **10 tokens** - Reward when your review receives a helpful vote
- Configurable reward pool with funding mechanism

### 🗳️ Community Voting
- Vote reviews as helpful or unhelpful
- Cannot vote on your own reviews
- One vote per user per review
- Helpful votes reward the original reviewer

### 👮 Moderation System
- Contract owner can add/remove moderators
- Moderators can verify reviews for authenticity
- Moderators can deactivate/reactivate venues
- Multi-level access control

## Smart Contract Functions

### Public Functions

#### Venue Operations
```clarity
(add-venue (name (string-ascii 100)) (location (string-ascii 100)))
```
Creates a new venue. Returns venue-id.

```clarity
(deactivate-venue (venue-id uint))
(reactivate-venue (venue-id uint))
```
Moderator/owner functions to control venue status.

#### Review Operations
```clarity
(submit-review (venue-id uint) (rating uint) (content-hash (string-ascii 64)))
```
Submit a review. Rating must be 1-5. Returns review-id.

```clarity
(verify-review (review-id uint))
```
Moderator/owner function to verify review authenticity.

```clarity
(vote-review (review-id uint) (helpful bool))
```
Vote on a review. True = helpful, False = unhelpful.

#### Token Operations
```clarity
(withdraw-rewards (amount uint))
```
Withdraw accumulated token rewards.

```clarity
(fund-reward-pool (amount uint))
```
Add tokens to the reward pool (max 1,000,000 per transaction).

#### Administration
```clarity
(add-moderator (moderator principal))
(remove-moderator (moderator principal))
```
Owner-only functions to manage moderators.

### Read-Only Functions

```clarity
(get-venue (venue-id uint))
(get-review (review-id uint))
(get-user-balance (user principal))
(has-reviewed (user principal) (venue-id uint))
(get-user-review-for-venue (user principal) (venue-id uint))
(get-total-reviews)
(get-total-venues)
(get-reward-pool)
(is-moderator (user principal))
(get-review-vote (voter principal) (review-id uint))
```

## Data Structures

### Venue
```clarity
{
  name: (string-ascii 100),
  location: (string-ascii 100),
  total-reviews: uint,
  avg-rating: uint,
  active: bool
}
```

### Review
```clarity
{
  reviewer: principal,
  venue-id: uint,
  rating: uint,
  content-hash: (string-ascii 64),
  timestamp: uint,
  verified: bool,
  helpful-votes: uint,
  unhelpful-votes: uint
}
```

### User Balance
```clarity
{
  balance: uint,
  total-reviews: uint,
  verified-reviews: uint
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR_INVALID_PARAMS | Invalid input parameters |
| u102 | ERR_ALREADY_REVIEWED | User already reviewed this venue |
| u103 | ERR_REVIEW_NOT_FOUND | Review ID doesn't exist |
| u104 | ERR_INSUFFICIENT_BALANCE | Not enough tokens |
| u105 | ERR_VENUE_NOT_FOUND | Venue ID doesn't exist |
| u106 | ERR_ALREADY_VERIFIED | Review already verified |
| u107 | ERR_INVALID_RATING | Rating not between 1-5 |
| u108 | ERR_CANNOT_VOTE_OWN | Cannot vote on own review |
| u109 | ERR_ALREADY_VOTED | Already voted on this review |
| u110 | ERR_INVALID_AMOUNT | Invalid amount specified |

## Security Features

- ✅ Input validation on all parameters
- ✅ Range checks on IDs and amounts
- ✅ Duplicate prevention (reviews, votes)
- ✅ Authorization checks for privileged operations
- ✅ Balance verification before withdrawals
- ✅ Overflow protection with max limits
- ✅ No unchecked data warnings

## Usage Example

```clarity
;; 1. Add a venue
(contract-call? .travel-review add-venue "Sunset Hotel" "Bali, Indonesia")
;; Returns: (ok u1)

;; 2. Submit a review
(contract-call? .travel-review submit-review u1 u5 "QmX...contentHash")
;; Returns: (ok u1)
;; User receives 100 tokens

;; 3. Moderator verifies review
(contract-call? .travel-review verify-review u1)
;; Returns: (ok true)
;; Reviewer receives 50 bonus tokens

;; 4. Another user votes review as helpful
(contract-call? .travel-review vote-review u1 true)
;; Returns: (ok true)
;; Original reviewer receives 10 tokens

;; 5. Check user balance
(contract-call? .travel-review get-user-balance 'ST1...)
;; Returns: { balance: u160, total-reviews: u1, verified-reviews: u1 }

;; 6. Withdraw rewards
(contract-call? .travel-review withdraw-rewards u100)
;; Returns: (ok u100)
```

## Integration Notes

### Content Storage
Store review content off-chain (IPFS, Arweave, etc.) and reference via `content-hash`. This keeps on-chain costs low while maintaining immutability.

### Rating Calculation
Average ratings are automatically updated when reviews are submitted using weighted averages.

### Reward Pool Management
- Initial pool: 100,000 tokens
- Max funding per transaction: 1,000,000 tokens
- Monitor pool levels to ensure continuous rewards

