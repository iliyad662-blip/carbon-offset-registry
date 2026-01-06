;; Carbon Offset Registry Smart Contract
;; A decentralized system for verifying, issuing, and trading carbon reduction certificates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-owner (err u105))
(define-constant err-already-retired (err u106))
(define-constant err-not-for-sale (err u107))
(define-constant err-invalid-price (err u108))
(define-constant err-already-verified (err u109))
(define-constant err-not-verified (err u110))
(define-constant err-submission-not-approved (err u111))
(define-constant err-invalid-verifier (err u112))

;; Data Variables
(define-data-var certificate-id-nonce uint u0)
(define-data-var submission-id-nonce uint u0)
(define-data-var total-certificates-issued uint u0)
(define-data-var total-co2-offset uint u0)
(define-data-var total-retired-certificates uint u0)

;; Data Maps

;; Authorized verifiers who can approve carbon reduction claims
(define-map authorized-verifiers principal bool)

;; Certificate data structure
(define-map certificates
  uint
  {
    owner: principal,
    project-name: (string-ascii 100),
    project-description: (string-ascii 500),
    co2-reduction-kg: uint,
    issuance-block: uint,
    verifier: principal,
    is-retired: bool,
    retirement-block: (optional uint),
    metadata-uri: (string-ascii 256)
  }
)

;; Certificate ownership by principal
(define-map certificate-ownership
  { certificate-id: uint }
  { owner: principal }
)

;; Marketplace listings
(define-map certificate-listings
  uint
  {
    price: uint,
    seller: principal
  }
)

;; Verification submissions
(define-map verification-submissions
  uint
  {
    submitter: principal,
    project-name: (string-ascii 100),
    project-description: (string-ascii 500),
    co2-reduction-kg: uint,
    evidence-uri: (string-ascii 256),
    submission-block: uint,
    status: (string-ascii 20),
    verifier: (optional principal),
    verification-notes: (optional (string-ascii 500))
  }
)

;; Track certificates by owner
(define-map owner-certificates
  { owner: principal, certificate-id: uint }
  bool
)

;; Track retired certificates for compliance
(define-map retired-certificates
  uint
  {
    retired-by: principal,
    retirement-block: uint,
    retirement-reason: (string-ascii 256)
  }
)

;; Read-only functions

(define-read-only (get-certificate (certificate-id uint))
  (map-get? certificates certificate-id)
)

(define-read-only (get-certificate-owner (certificate-id uint))
  (match (map-get? certificates certificate-id)
    certificate (some (get owner certificate))
    none
  )
)

(define-read-only (is-verifier (address principal))
  (default-to false (map-get? authorized-verifiers address))
)

(define-read-only (get-listing (certificate-id uint))
  (map-get? certificate-listings certificate-id)
)

(define-read-only (get-submission (submission-id uint))
  (map-get? verification-submissions submission-id)
)

(define-read-only (is-certificate-retired (certificate-id uint))
  (match (map-get? certificates certificate-id)
    certificate (get is-retired certificate)
    false
  )
)

(define-read-only (get-retirement-info (certificate-id uint))
  (map-get? retired-certificates certificate-id)
)

(define-read-only (get-total-certificates)
  (var-get total-certificates-issued)
)

(define-read-only (get-total-co2-offset)
  (var-get total-co2-offset)
)

(define-read-only (get-total-retired)
  (var-get total-retired-certificates)
)

(define-read-only (get-contract-owner)
  contract-owner
)

(define-read-only (owns-certificate (owner principal) (certificate-id uint))
  (default-to false (map-get? owner-certificates { owner: owner, certificate-id: certificate-id }))
)

;; Private functions

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (validate-verifier)
  (is-verifier tx-sender)
)

;; Public functions

;; Admin function to authorize verifiers
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers verifier true))
  )
)

;; Admin function to remove verifiers
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-delete authorized-verifiers verifier))
  )
)

;; Submit a carbon reduction project for verification
(define-public (submit-for-verification
  (project-name (string-ascii 100))
  (project-description (string-ascii 500))
  (co2-reduction-kg uint)
  (evidence-uri (string-ascii 256))
)
  (let
    (
      (submission-id (var-get submission-id-nonce))
    )
    (asserts! (> co2-reduction-kg u0) err-invalid-amount)
    (map-set verification-submissions
      submission-id
      {
        submitter: tx-sender,
        project-name: project-name,
        project-description: project-description,
        co2-reduction-kg: co2-reduction-kg,
        evidence-uri: evidence-uri,
        submission-block: burn-block-height,
        status: "pending",
        verifier: none,
        verification-notes: none
      }
    )
    (var-set submission-id-nonce (+ submission-id u1))
    (ok submission-id)
  )
)

;; Verifier approves a submission
(define-public (approve-submission (submission-id uint) (notes (string-ascii 500)))
  (let
    (
      (submission (unwrap! (map-get? verification-submissions submission-id) err-not-found))
    )
    (asserts! (validate-verifier) err-not-authorized)
    (asserts! (is-eq (get status submission) "pending") err-already-verified)
    (map-set verification-submissions
      submission-id
      (merge submission {
        status: "approved",
        verifier: (some tx-sender),
        verification-notes: (some notes)
      })
    )
    (ok true)
  )
)

;; Verifier rejects a submission
(define-public (reject-submission (submission-id uint) (notes (string-ascii 500)))
  (let
    (
      (submission (unwrap! (map-get? verification-submissions submission-id) err-not-found))
    )
    (asserts! (validate-verifier) err-not-authorized)
    (asserts! (is-eq (get status submission) "pending") err-already-verified)
    (map-set verification-submissions
      submission-id
      (merge submission {
        status: "rejected",
        verifier: (some tx-sender),
        verification-notes: (some notes)
      })
    )
    (ok true)
  )
)

;; Issue a certificate based on approved submission
(define-public (issue-certificate
  (submission-id uint)
  (metadata-uri (string-ascii 256))
)
  (let
    (
      (submission (unwrap! (map-get? verification-submissions submission-id) err-not-found))
      (certificate-id (var-get certificate-id-nonce))
      (verifier-principal (unwrap! (get verifier submission) err-not-verified))
    )
    (asserts! (is-eq (get status submission) "approved") err-submission-not-approved)
    (asserts! (is-eq (get submitter submission) tx-sender) err-not-authorized)
    (map-set certificates
      certificate-id
      {
        owner: tx-sender,
        project-name: (get project-name submission),
        project-description: (get project-description submission),
        co2-reduction-kg: (get co2-reduction-kg submission),
        issuance-block: burn-block-height,
        verifier: verifier-principal,
        is-retired: false,
        retirement-block: none,
        metadata-uri: metadata-uri
      }
    )
    (map-set certificate-ownership
      { certificate-id: certificate-id }
      { owner: tx-sender }
    )
    (map-set owner-certificates
      { owner: tx-sender, certificate-id: certificate-id }
      true
    )
    (var-set certificate-id-nonce (+ certificate-id u1))
    (var-set total-certificates-issued (+ (var-get total-certificates-issued) u1))
    (var-set total-co2-offset (+ (var-get total-co2-offset) (get co2-reduction-kg submission)))
    (ok certificate-id)
  )
)

;; Transfer certificate to another address
(define-public (transfer-certificate (certificate-id uint) (recipient principal))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
    )
    (asserts! (is-eq (get owner certificate) tx-sender) err-not-owner)
    (asserts! (not (get is-retired certificate)) err-already-retired)
    (map-set certificates
      certificate-id
      (merge certificate { owner: recipient })
    )
    (map-set certificate-ownership
      { certificate-id: certificate-id }
      { owner: recipient }
    )
    (map-delete owner-certificates { owner: tx-sender, certificate-id: certificate-id })
    (map-set owner-certificates { owner: recipient, certificate-id: certificate-id } true)
    (map-delete certificate-listings certificate-id)
    (ok true)
  )
)

;; List certificate for sale
(define-public (list-certificate-for-sale (certificate-id uint) (price uint))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
    )
    (asserts! (is-eq (get owner certificate) tx-sender) err-not-owner)
    (asserts! (not (get is-retired certificate)) err-already-retired)
    (asserts! (> price u0) err-invalid-price)
    (map-set certificate-listings
      certificate-id
      {
        price: price,
        seller: tx-sender
      }
    )
    (ok true)
  )
)

;; Remove certificate from sale
(define-public (unlist-certificate (certificate-id uint))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
    )
    (asserts! (is-eq (get owner certificate) tx-sender) err-not-owner)
    (ok (map-delete certificate-listings certificate-id))
  )
)

;; Buy a listed certificate
(define-public (buy-certificate (certificate-id uint))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
      (listing (unwrap! (map-get? certificate-listings certificate-id) err-not-for-sale))
      (price (get price listing))
      (seller (get seller listing))
    )
    (asserts! (not (get is-retired certificate)) err-already-retired)
    (asserts! (is-eq (get owner certificate) seller) err-not-owner)
    (try! (stx-transfer? price tx-sender seller))
    (map-set certificates
      certificate-id
      (merge certificate { owner: tx-sender })
    )
    (map-set certificate-ownership
      { certificate-id: certificate-id }
      { owner: tx-sender }
    )
    (map-delete owner-certificates { owner: seller, certificate-id: certificate-id })
    (map-set owner-certificates { owner: tx-sender, certificate-id: certificate-id } true)
    (map-delete certificate-listings certificate-id)
    (ok true)
  )
)

;; Retire a certificate (permanent)
(define-public (retire-certificate (certificate-id uint) (retirement-reason (string-ascii 256)))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
    )
    (asserts! (is-eq (get owner certificate) tx-sender) err-not-owner)
    (asserts! (not (get is-retired certificate)) err-already-retired)
    (map-set certificates
      certificate-id
      (merge certificate {
        is-retired: true,
        retirement-block: (some burn-block-height)
      })
    )
    (map-set retired-certificates
      certificate-id
      {
        retired-by: tx-sender,
        retirement-block: burn-block-height,
        retirement-reason: retirement-reason
      }
    )
    (map-delete certificate-listings certificate-id)
    (var-set total-retired-certificates (+ (var-get total-retired-certificates) u1))
    (ok true)
  )
)

;; Batch transfer multiple certificates
(define-public (batch-transfer (certificate-ids (list 50 uint)) (recipient principal))
  (ok (map transfer-certificate-helper certificate-ids (list recipient recipient recipient recipient recipient 
    recipient recipient recipient recipient recipient recipient recipient recipient recipient recipient 
    recipient recipient recipient recipient recipient recipient recipient recipient recipient recipient 
    recipient recipient recipient recipient recipient recipient recipient recipient recipient recipient 
    recipient recipient recipient recipient recipient recipient recipient recipient recipient recipient 
    recipient recipient recipient recipient recipient)))
)

(define-private (transfer-certificate-helper (certificate-id uint) (recipient principal))
  (match (transfer-certificate certificate-id recipient)
    success true
    error false
  )
)

;; Update certificate metadata URI
(define-public (update-metadata-uri (certificate-id uint) (new-uri (string-ascii 256)))
  (let
    (
      (certificate (unwrap! (map-get? certificates certificate-id) err-not-found))
    )
    (asserts! (is-eq (get owner certificate) tx-sender) err-not-owner)
    (map-set certificates
      certificate-id
      (merge certificate { metadata-uri: new-uri })
    )
    (ok true)
  )
)

;; title: carbon-registry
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

