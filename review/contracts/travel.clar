;; Travel Review Incentives Smart Contract
;; Incentivizes quality travel reviews with token rewards

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_PARAMS (err u101))
(define-constant ERR_ALREADY_REVIEWED (err u102))
(define-constant ERR_REVIEW_NOT_FOUND (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_VENUE_NOT_FOUND (err u105))
(define-constant ERR_ALREADY_VERIFIED (err u106))
(define-constant ERR_INVALID_RATING (err u107))
(define-constant ERR_CANNOT_VOTE_OWN (err u108))
(define-constant ERR_ALREADY_VOTED (err u109))
(define-constant ERR_INVALID_AMOUNT (err u110))

;; Token rewards
(define-constant REVIEW_REWARD u100)
(define-constant VERIFIED_BONUS u50)
(define-constant HELPFUL_VOTE_REWARD u10)
(define-constant MAX_FUNDING u1000000)

;; Data Variables
(define-data-var total-reviews uint u0)
(define-data-var total-venues uint u0)
(define-data-var reward-pool uint u100000)

;; Data Maps
(define-map venues 
  { venue-id: uint }
  { name: (string-ascii 100), location: (string-ascii 100), total-reviews: uint, avg-rating: uint, active: bool })

(define-map reviews
  { review-id: uint }
  { reviewer: principal, venue-id: uint, rating: uint, content-hash: (string-ascii 64), 
    timestamp: uint, verified: bool, helpful-votes: uint, unhelpful-votes: uint })

(define-map user-venue-reviews
  { user: principal, venue-id: uint }
  { review-id: uint })

(define-map user-balances
  { user: principal }
  { balance: uint, total-reviews: uint, verified-reviews: uint })

(define-map review-votes
  { voter: principal, review-id: uint }
  { vote: bool })

(define-map moderators
  { moderator: principal }
  { active: bool })

;; Read-only functions
(define-read-only (get-venue (venue-id uint))
  (map-get? venues { venue-id: venue-id }))

(define-read-only (get-review (review-id uint))
  (map-get? reviews { review-id: review-id }))

(define-read-only (get-user-balance (user principal))
  (default-to { balance: u0, total-reviews: u0, verified-reviews: u0 }
    (map-get? user-balances { user: user })))

(define-read-only (has-reviewed (user principal) (venue-id uint))
  (is-some (map-get? user-venue-reviews { user: user, venue-id: venue-id })))

(define-read-only (get-user-review-for-venue (user principal) (venue-id uint))
  (map-get? user-venue-reviews { user: user, venue-id: venue-id }))

(define-read-only (get-total-reviews)
  (var-get total-reviews))

(define-read-only (get-total-venues)
  (var-get total-venues))

(define-read-only (get-reward-pool)
  (var-get reward-pool))

(define-read-only (is-moderator (user principal))
  (default-to false (get active (map-get? moderators { moderator: user }))))

(define-read-only (get-review-vote (voter principal) (review-id uint))
  (map-get? review-votes { voter: voter, review-id: review-id }))

;; Private functions
(define-private (update-user-balance (user principal) (amount uint))
  (let ((current-data (get-user-balance user)))
    (map-set user-balances { user: user }
      { balance: (+ (get balance current-data) amount),
        total-reviews: (get total-reviews current-data),
        verified-reviews: (get verified-reviews current-data) })))

(define-private (update-venue-rating (venue-id uint) (new-rating uint))
  (match (map-get? venues { venue-id: venue-id })
    venue-data
    (let ((total (get total-reviews venue-data))
          (current-avg (get avg-rating venue-data))
          (new-total (+ total u1))
          (new-avg (/ (+ (* current-avg total) new-rating) new-total)))
      (map-set venues { venue-id: venue-id }
        (merge venue-data { total-reviews: new-total, avg-rating: new-avg })))
    false))

;; Public functions
(define-public (add-venue (name (string-ascii 100)) (location (string-ascii 100)))
  (let ((venue-id (+ (var-get total-venues) u1)))
    (asserts! (> (len name) u0) ERR_INVALID_PARAMS)
    (asserts! (> (len location) u0) ERR_INVALID_PARAMS)
    (map-set venues { venue-id: venue-id }
      { name: name, location: location, total-reviews: u0, avg-rating: u0, active: true })
    (var-set total-venues venue-id)
    (ok venue-id)))

(define-public (submit-review (venue-id uint) (rating uint) (content-hash (string-ascii 64)))
  (let ((review-id (+ (var-get total-reviews) u1))
        (reviewer tx-sender)
        (venue (unwrap! (map-get? venues { venue-id: venue-id }) ERR_VENUE_NOT_FOUND)))
    (asserts! (get active venue) ERR_VENUE_NOT_FOUND)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    (asserts! (> (len content-hash) u0) ERR_INVALID_PARAMS)
    (asserts! (not (has-reviewed reviewer venue-id)) ERR_ALREADY_REVIEWED)
    (asserts! (>= (var-get reward-pool) REVIEW_REWARD) ERR_INSUFFICIENT_BALANCE)
    
    (map-set reviews { review-id: review-id }
      { reviewer: reviewer, venue-id: venue-id, rating: rating, content-hash: content-hash,
        timestamp: block-height, verified: false, helpful-votes: u0, unhelpful-votes: u0 })
    
    (map-set user-venue-reviews { user: reviewer, venue-id: venue-id }
      { review-id: review-id })
    
    (let ((user-data (get-user-balance reviewer)))
      (map-set user-balances { user: reviewer }
        { balance: (+ (get balance user-data) REVIEW_REWARD),
          total-reviews: (+ (get total-reviews user-data) u1),
          verified-reviews: (get verified-reviews user-data) }))
    
    (var-set total-reviews review-id)
    (var-set reward-pool (- (var-get reward-pool) REVIEW_REWARD))
    (update-venue-rating venue-id rating)
    (ok review-id)))

(define-public (verify-review (review-id uint))
  (let ((review-data (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND))
        (reviewer (get reviewer (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND)))
        (is-verified (get verified (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND))))
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-moderator tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (not is-verified) ERR_ALREADY_VERIFIED)
    (asserts! (>= (var-get reward-pool) VERIFIED_BONUS) ERR_INSUFFICIENT_BALANCE)
    (asserts! (<= review-id (var-get total-reviews)) ERR_REVIEW_NOT_FOUND)
    
    (map-set reviews { review-id: review-id }
      (merge review-data { verified: true }))
    
    (let ((user-data (get-user-balance reviewer)))
      (map-set user-balances { user: reviewer }
        { balance: (+ (get balance user-data) VERIFIED_BONUS),
          total-reviews: (get total-reviews user-data),
          verified-reviews: (+ (get verified-reviews user-data) u1) }))
    
    (var-set reward-pool (- (var-get reward-pool) VERIFIED_BONUS))
    (ok true)))

(define-public (vote-review (review-id uint) (helpful bool))
  (let ((review-data (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND))
        (voter tx-sender)
        (reviewer (get reviewer (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND)))
        (current-helpful (get helpful-votes (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND)))
        (current-unhelpful (get unhelpful-votes (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND))))
    (asserts! (<= review-id (var-get total-reviews)) ERR_REVIEW_NOT_FOUND)
    (asserts! (not (is-eq voter reviewer)) ERR_CANNOT_VOTE_OWN)
    (asserts! (is-none (map-get? review-votes { voter: voter, review-id: review-id })) ERR_ALREADY_VOTED)
    
    (map-set review-votes { voter: voter, review-id: review-id } { vote: helpful })
    
    (if helpful
      (begin
        (map-set reviews { review-id: review-id }
          (merge review-data { helpful-votes: (+ current-helpful u1) }))
        (if (>= (var-get reward-pool) HELPFUL_VOTE_REWARD)
          (begin
            (update-user-balance reviewer HELPFUL_VOTE_REWARD)
            (var-set reward-pool (- (var-get reward-pool) HELPFUL_VOTE_REWARD))
            (ok true))
          (ok true)))
      (begin
        (map-set reviews { review-id: review-id }
          (merge review-data { unhelpful-votes: (+ current-unhelpful u1) }))
        (ok true)))))

(define-public (withdraw-rewards (amount uint))
  (let ((user-data (get-user-balance tx-sender)))
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get balance user-data) amount) ERR_INSUFFICIENT_BALANCE)
    (map-set user-balances { user: tx-sender }
      (merge user-data { balance: (- (get balance user-data) amount) }))
    (ok amount)))

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount MAX_FUNDING) ERR_INVALID_AMOUNT)
    (asserts! (<= (+ (var-get reward-pool) amount) MAX_FUNDING) ERR_INVALID_AMOUNT)
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)))

(define-public (add-moderator (moderator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq moderator CONTRACT_OWNER)) ERR_INVALID_PARAMS)
    (map-set moderators { moderator: moderator } { active: true })
    (ok true)))

(define-public (remove-moderator (moderator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? moderators { moderator: moderator })) ERR_UNAUTHORIZED)
    (map-set moderators { moderator: moderator } { active: false })
    (ok true)))

(define-public (deactivate-venue (venue-id uint))
  (let ((venue-data (unwrap! (map-get? venues { venue-id: venue-id }) ERR_VENUE_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-moderator tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (<= venue-id (var-get total-venues)) ERR_VENUE_NOT_FOUND)
    (asserts! (get active venue-data) ERR_INVALID_PARAMS)
    (map-set venues { venue-id: venue-id }
      (merge venue-data { active: false }))
    (ok true)))

(define-public (reactivate-venue (venue-id uint))
  (let ((venue-data (unwrap! (map-get? venues { venue-id: venue-id }) ERR_VENUE_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-moderator tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (<= venue-id (var-get total-venues)) ERR_VENUE_NOT_FOUND)
    (asserts! (not (get active venue-data)) ERR_INVALID_PARAMS)
    (map-set venues { venue-id: venue-id }
      (merge venue-data { active: true }))
    (ok true)))