;; Carbon Offset Registry Smart Contract
;; A blockchain-based system for tracking carbon emissions and managing transparent carbon credit offsets

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-credits (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-provider (err u105))
(define-constant err-already-retired (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-invalid-price (err u108))
(define-constant err-credit-not-active (err u109))
(define-constant err-provider-not-verified (err u110))
(define-constant err-emission-exists (err u111))
(define-constant err-invalid-category (err u112))

;; Data Variables
(define-data-var next-emission-id uint u1)
(define-data-var next-credit-batch-id uint u1)
(define-data-var next-retirement-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var total-emissions-registered uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-retired uint u0)
(define-data-var platform-fee-percentage uint u2)

;; Emission categories
(define-constant category-transportation u1)
(define-constant category-energy u2)
(define-constant category-consumption u3)
(define-constant category-waste u4)
(define-constant category-other u5)

;; Data Maps

;; User emission records
(define-map emission-records
  { emission-id: uint }
  {
    user: principal,
    amount-kg: uint,
    category: uint,
    description: (string-ascii 256),
    timestamp: uint,
    block-height: uint
  }
)

;; User emission tracking by user
(define-map user-emissions
  { user: principal }
  {
    total-emissions: uint,
    emission-count: uint,
    last-emission-id: uint
  }
)

;; Carbon credit providers
(define-map credit-providers
  { provider-id: uint }
  {
    provider-address: principal,
    name: (string-ascii 128),
    verified: bool,
    total-credits-issued: uint,
    registration-block: uint
  }
)

;; Provider lookup by address
(define-map provider-lookup
  { provider-address: principal }
  { provider-id: uint }
)

;; Carbon credit batches
(define-map credit-batches
  { batch-id: uint }
  {
    provider-id: uint,
    total-credits: uint,
    remaining-credits: uint,
    price-per-credit: uint,
    project-name: (string-ascii 256),
    verification-standard: (string-ascii 128),
    issuance-block: uint,
    active: bool
  }
)

;; User carbon credit balances
(define-map user-credit-balances
  { user: principal, batch-id: uint }
  { balance: uint }
)

;; User total credits
(define-map user-total-credits
  { user: principal }
  { total-balance: uint }
)

;; Retirement records
(define-map retirement-records
  { retirement-id: uint }
  {
    user: principal,
    batch-id: uint,
    amount-retired: uint,
    emission-id-linked: (optional uint),
    retirement-block: uint,
    timestamp: uint,
    reason: (string-ascii 256)
  }
)

;; User retirement tracking
(define-map user-retirements
  { user: principal }
  {
    total-retired: uint,
    retirement-count: uint,
    last-retirement-id: uint
  }
)

;; Provider verification status
(define-map provider-verification-requests
  { request-id: uint }
  {
    provider-address: principal,
    name: (string-ascii 128),
    documentation: (string-ascii 512),
    request-block: uint,
    status: (string-ascii 32)
  }
)

;; Read-only functions

(define-read-only (get-emission-record (emission-id uint))
  (map-get? emission-records { emission-id: emission-id })
)

(define-read-only (get-user-emissions (user principal))
  (map-get? user-emissions { user: user })
)

(define-read-only (get-provider-info (provider-id uint))
  (map-get? credit-providers { provider-id: provider-id })
)

(define-read-only (get-provider-by-address (provider-address principal))
  (match (map-get? provider-lookup { provider-address: provider-address })
    lookup (map-get? credit-providers { provider-id: (get provider-id lookup) })
    none
  )
)

(define-read-only (get-credit-batch (batch-id uint))
  (map-get? credit-batches { batch-id: batch-id })
)

(define-read-only (get-user-credit-balance (user principal) (batch-id uint))
  (default-to 
    { balance: u0 }
    (map-get? user-credit-balances { user: user, batch-id: batch-id })
  )
)

(define-read-only (get-user-total-balance (user principal))
  (default-to
    { total-balance: u0 }
    (map-get? user-total-credits { user: user })
  )
)

(define-read-only (get-retirement-record (retirement-id uint))
  (map-get? retirement-records { retirement-id: retirement-id })
)

(define-read-only (get-user-retirement-stats (user principal))
  (map-get? user-retirements { user: user })
)

(define-read-only (calculate-net-carbon-balance (user principal))
  (let
    (
      (emissions-data (default-to { total-emissions: u0, emission-count: u0, last-emission-id: u0 }
                                    (map-get? user-emissions { user: user })))
      (retirements-data (default-to { total-retired: u0, retirement-count: u0, last-retirement-id: u0 }
                                      (map-get? user-retirements { user: user })))
      (total-emissions (get total-emissions emissions-data))
      (total-retired (get total-retired retirements-data))
    )
    {
      total-emissions: total-emissions,
      total-offsets: total-retired,
      net-balance: (if (>= total-retired total-emissions)
                      u0
                      (- total-emissions total-retired)),
      is-carbon-neutral: (>= total-retired total-emissions)
    }
  )
)

(define-read-only (get-platform-statistics)
  {
    total-emissions: (var-get total-emissions-registered),
    total-credits-issued: (var-get total-credits-issued),
    total-credits-retired: (var-get total-credits-retired),
    next-emission-id: (var-get next-emission-id),
    next-batch-id: (var-get next-credit-batch-id),
    next-retirement-id: (var-get next-retirement-id),
    platform-fee: (var-get platform-fee-percentage)
  }
)

;; Public functions

;; Register carbon emissions
(define-public (register-emission (amount-kg uint) (category uint) (description (string-ascii 256)))
  (let
    (
      (emission-id (var-get next-emission-id))
      (user-data (default-to 
                   { total-emissions: u0, emission-count: u0, last-emission-id: u0 }
                   (map-get? user-emissions { user: tx-sender })))
    )
    (asserts! (> amount-kg u0) err-invalid-amount)
    (asserts! (and (>= category u1) (<= category u5)) err-invalid-category)
    
    ;; Store emission record
    (map-set emission-records
      { emission-id: emission-id }
      {
        user: tx-sender,
        amount-kg: amount-kg,
        category: category,
        description: description,
        timestamp: stacks-block-height,
        block-height: stacks-block-height
      }
    )
    
    ;; Update user emissions
    (map-set user-emissions
      { user: tx-sender }
      {
        total-emissions: (+ (get total-emissions user-data) amount-kg),
        emission-count: (+ (get emission-count user-data) u1),
        last-emission-id: emission-id
      }
    )
    
    ;; Update global stats
    (var-set total-emissions-registered (+ (var-get total-emissions-registered) amount-kg))
    (var-set next-emission-id (+ emission-id u1))
    
    (ok emission-id)
  )
)

;; Register as carbon credit provider
(define-public (register-provider (name (string-ascii 128)))
  (let
    (
      (provider-id (var-get next-provider-id))
      (existing-provider (map-get? provider-lookup { provider-address: tx-sender }))
    )
    (asserts! (is-none existing-provider) err-already-exists)
    
    (map-set credit-providers
      { provider-id: provider-id }
      {
        provider-address: tx-sender,
        name: name,
        verified: false,
        total-credits-issued: u0,
        registration-block: stacks-block-height
      }
    )
    
    (map-set provider-lookup
      { provider-address: tx-sender }
      { provider-id: provider-id }
    )
    
    (var-set next-provider-id (+ provider-id u1))
    (ok provider-id)
  )
)

;; Verify provider (admin only)
(define-public (verify-provider (provider-id uint))
  (let
    (
      (provider-data (unwrap! (map-get? credit-providers { provider-id: provider-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set credit-providers
      { provider-id: provider-id }
      (merge provider-data { verified: true })
    )
    
    (ok true)
  )
)

;; Issue carbon credit batch
(define-public (issue-credit-batch 
                 (total-credits uint)
                 (price-per-credit uint)
                 (project-name (string-ascii 256))
                 (verification-standard (string-ascii 128)))
  (let
    (
      (batch-id (var-get next-credit-batch-id))
      (provider-lookup-data (unwrap! (map-get? provider-lookup { provider-address: tx-sender }) err-not-provider))
      (provider-id (get provider-id provider-lookup-data))
      (provider-data (unwrap! (map-get? credit-providers { provider-id: provider-id }) err-not-found))
    )
    (asserts! (get verified provider-data) err-provider-not-verified)
    (asserts! (> total-credits u0) err-invalid-amount)
    (asserts! (> price-per-credit u0) err-invalid-price)
    
    ;; Create credit batch
    (map-set credit-batches
      { batch-id: batch-id }
      {
        provider-id: provider-id,
        total-credits: total-credits,
        remaining-credits: total-credits,
        price-per-credit: price-per-credit,
        project-name: project-name,
        verification-standard: verification-standard,
        issuance-block: stacks-block-height,
        active: true
      }
    )
    
    ;; Update provider stats
    (map-set credit-providers
      { provider-id: provider-id }
      (merge provider-data 
        { total-credits-issued: (+ (get total-credits-issued provider-data) total-credits) })
    )
    
    ;; Update global stats
    (var-set total-credits-issued (+ (var-get total-credits-issued) total-credits))
    (var-set next-credit-batch-id (+ batch-id u1))
    
    (ok batch-id)
  )
)

;; Purchase carbon credits
(define-public (purchase-credits (batch-id uint) (amount uint))
  (let
    (
      (batch-data (unwrap! (map-get? credit-batches { batch-id: batch-id }) err-not-found))
      (current-balance (get balance (get-user-credit-balance tx-sender batch-id)))
      (total-balance-data (get-user-total-balance tx-sender))
      (total-cost (* amount (get price-per-credit batch-data)))
    )
    (asserts! (get active batch-data) err-credit-not-active)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get remaining-credits batch-data) amount) err-insufficient-credits)
    
    ;; Update batch remaining credits
    (map-set credit-batches
      { batch-id: batch-id }
      (merge batch-data 
        { remaining-credits: (- (get remaining-credits batch-data) amount) })
    )
    
    ;; Update user balance for specific batch
    (map-set user-credit-balances
      { user: tx-sender, batch-id: batch-id }
      { balance: (+ current-balance amount) }
    )
    
    ;; Update user total balance
    (map-set user-total-credits
      { user: tx-sender }
      { total-balance: (+ (get total-balance total-balance-data) amount) }
    )
    
    (ok { amount: amount, total-cost: total-cost, batch-id: batch-id })
  )
)

;; Retire carbon credits to offset emissions
(define-public (retire-credits 
                 (batch-id uint)
                 (amount uint)
                 (emission-id-linked (optional uint))
                 (reason (string-ascii 256)))
  (let
    (
      (retirement-id (var-get next-retirement-id))
      (current-balance (get balance (get-user-credit-balance tx-sender batch-id)))
      (total-balance-data (get-user-total-balance tx-sender))
      (retirement-data (default-to 
                         { total-retired: u0, retirement-count: u0, last-retirement-id: u0 }
                         (map-get? user-retirements { user: tx-sender })))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-balance amount) err-insufficient-credits)
    
    ;; Verify emission exists if linked
    (match emission-id-linked
      emission-id
        (begin
          (asserts! (is-some (map-get? emission-records { emission-id: emission-id })) err-not-found)
          true
        )
      true
    )
    
    ;; Create retirement record
    (map-set retirement-records
      { retirement-id: retirement-id }
      {
        user: tx-sender,
        batch-id: batch-id,
        amount-retired: amount,
        emission-id-linked: emission-id-linked,
        retirement-block: stacks-block-height,
        timestamp: stacks-block-height,
        reason: reason
      }
    )
    
    ;; Update user credit balance
    (map-set user-credit-balances
      { user: tx-sender, batch-id: batch-id }
      { balance: (- current-balance amount) }
    )
    
    ;; Update user total balance
    (map-set user-total-credits
      { user: tx-sender }
      { total-balance: (- (get total-balance total-balance-data) amount) }
    )
    
    ;; Update user retirement stats
    (map-set user-retirements
      { user: tx-sender }
      {
        total-retired: (+ (get total-retired retirement-data) amount),
        retirement-count: (+ (get retirement-count retirement-data) u1),
        last-retirement-id: retirement-id
      }
    )
    
    ;; Update global stats
    (var-set total-credits-retired (+ (var-get total-credits-retired) amount))
    (var-set next-retirement-id (+ retirement-id u1))
    
    (ok retirement-id)
  )
)

;; Transfer credits between users
(define-public (transfer-credits (recipient principal) (batch-id uint) (amount uint))
  (let
    (
      (sender-balance (get balance (get-user-credit-balance tx-sender batch-id)))
      (recipient-balance (get balance (get-user-credit-balance recipient batch-id)))
      (sender-total (get total-balance (get-user-total-balance tx-sender)))
      (recipient-total (get total-balance (get-user-total-balance recipient)))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= sender-balance amount) err-insufficient-credits)
    (asserts! (not (is-eq tx-sender recipient)) err-unauthorized)
    
    ;; Update sender balance
    (map-set user-credit-balances
      { user: tx-sender, batch-id: batch-id }
      { balance: (- sender-balance amount) }
    )
    
    (map-set user-total-credits
      { user: tx-sender }
      { total-balance: (- sender-total amount) }
    )
    
    ;; Update recipient balance
    (map-set user-credit-balances
      { user: recipient, batch-id: batch-id }
      { balance: (+ recipient-balance amount) }
    )
    
    (map-set user-total-credits
      { user: recipient }
      { total-balance: (+ recipient-total amount) }
    )
    
    (ok true)
  )
)

;; Deactivate credit batch (provider only)
(define-public (deactivate-batch (batch-id uint))
  (let
    (
      (batch-data (unwrap! (map-get? credit-batches { batch-id: batch-id }) err-not-found))
      (provider-lookup-data (unwrap! (map-get? provider-lookup { provider-address: tx-sender }) err-not-provider))
      (provider-id (get provider-id provider-lookup-data))
    )
    (asserts! (is-eq provider-id (get provider-id batch-data)) err-unauthorized)
    
    (map-set credit-batches
      { batch-id: batch-id }
      (merge batch-data { active: false })
    )
    
    (ok true)
  )
)

;; Update platform fee (admin only)
(define-public (update-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percentage u10) err-invalid-amount)
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

;; title: carbon-offset-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

