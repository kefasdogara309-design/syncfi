;; SyncFi - Blockchain Audiovisual Sync Rights Manager
;; A comprehensive smart contract for managing music synchronization rights and licensing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-license-expired (err u106))
(define-constant err-license-not-approved (err u107))
(define-constant err-exclusive-conflict (err u108))
(define-constant err-payment-failed (err u109))
(define-constant err-invalid-percentage (err u110))

;; Data Variables
(define-data-var composition-counter uint u0)
(define-data-var license-counter uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% in basis points

;; Data Maps

;; Composition registry with metadata and ownership
(define-map compositions
  { composition-id: uint }
  {
    title: (string-ascii 100),
    artist: (string-ascii 100),
    rights-holder: principal,
    registration-block: uint,
    duration-seconds: uint,
    genre: (string-ascii 50),
    isrc-code: (string-ascii 12),
    default-license-fee: uint,
    default-royalty-percentage: uint,
    is-active: bool
  }
)

;; Co-ownership structure for split rights
(define-map composition-co-owners
  { composition-id: uint, owner: principal }
  { ownership-percentage: uint, is-active: bool }
)

;; License requests and active licenses
(define-map licenses
  { license-id: uint }
  {
    composition-id: uint,
    licensee: principal,
    license-type: (string-ascii 20),
    usage-scope: (string-ascii 30),
    territory: (string-ascii 50),
    start-block: uint,
    end-block: uint,
    license-fee: uint,
    royalty-percentage: uint,
    is-exclusive: bool,
    is-approved: bool,
    is-paid: bool,
    is-active: bool,
    request-block: uint,
    approval-block: uint
  }
)

;; Payment escrow tracking
(define-map escrow-balances
  { license-id: uint }
  { amount: uint, is-released: bool }
)

;; License usage tracking
(define-map license-usage
  { license-id: uint }
  {
    usage-count: uint,
    last-usage-block: uint,
    total-royalties-paid: uint
  }
)

;; Territory-specific exclusive licenses tracking
(define-map exclusive-licenses
  { composition-id: uint, territory: (string-ascii 50) }
  { license-id: uint, licensee: principal, end-block: uint }
)

;; Rights holder earnings
(define-map rights-holder-earnings
  { holder: principal }
  { total-earned: uint, total-withdrawn: uint, pending-balance: uint }
)

;; Read-only functions

(define-read-only (get-composition (composition-id uint))
  (map-get? compositions { composition-id: composition-id })
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

(define-read-only (get-co-owner-share (composition-id uint) (owner principal))
  (map-get? composition-co-owners { composition-id: composition-id, owner: owner })
)

(define-read-only (get-escrow-balance (license-id uint))
  (map-get? escrow-balances { license-id: license-id })
)

(define-read-only (get-license-usage (license-id uint))
  (map-get? license-usage { license-id: license-id })
)

(define-read-only (get-exclusive-license (composition-id uint) (territory (string-ascii 50)))
  (map-get? exclusive-licenses { composition-id: composition-id, territory: territory })
)

(define-read-only (get-rights-holder-earnings (holder principal))
  (default-to 
    { total-earned: u0, total-withdrawn: u0, pending-balance: u0 }
    (map-get? rights-holder-earnings { holder: holder })
  )
)

(define-read-only (get-composition-counter)
  (var-get composition-counter)
)

(define-read-only (get-license-counter)
  (var-get license-counter)
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
      (and 
        (get is-active license-data)
        (get is-approved license-data)
        (get is-paid license-data)
        (>= stacks-block-height (get start-block license-data))
        (<= stacks-block-height (get end-block license-data))
      )
    false
  )
)

(define-read-only (check-exclusive-conflict (composition-id uint) (territory (string-ascii 50)))
  (match (map-get? exclusive-licenses { composition-id: composition-id, territory: territory })
    exclusive-data
      (if (> (get end-block exclusive-data) stacks-block-height)
        (some (get licensee exclusive-data))
        none
      )
    none
  )
)

;; Private functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (update-earnings (holder principal) (amount uint))
  (let
    (
      (current-earnings (get-rights-holder-earnings holder))
      (new-total (+ (get total-earned current-earnings) amount))
      (new-pending (+ (get pending-balance current-earnings) amount))
    )
    (map-set rights-holder-earnings
      { holder: holder }
      {
        total-earned: new-total,
        total-withdrawn: (get total-withdrawn current-earnings),
        pending-balance: new-pending
      }
    )
  )
)

;; Public functions

;; Register a new musical composition
(define-public (register-composition 
  (title (string-ascii 100))
  (artist (string-ascii 100))
  (duration-seconds uint)
  (genre (string-ascii 50))
  (isrc-code (string-ascii 12))
  (default-license-fee uint)
  (default-royalty-percentage uint)
)
  (let
    (
      (new-id (+ (var-get composition-counter) u1))
    )
    (asserts! (<= default-royalty-percentage u10000) err-invalid-percentage)
    (map-set compositions
      { composition-id: new-id }
      {
        title: title,
        artist: artist,
        rights-holder: tx-sender,
        registration-block: stacks-block-height,
        duration-seconds: duration-seconds,
        genre: genre,
        isrc-code: isrc-code,
        default-license-fee: default-license-fee,
        default-royalty-percentage: default-royalty-percentage,
        is-active: true
      }
    )
    (var-set composition-counter new-id)
    (ok new-id)
  )
)

;; Add co-owner to a composition
(define-public (add-co-owner 
  (composition-id uint)
  (co-owner principal)
  (ownership-percentage uint)
)
  (let
    (
      (composition (unwrap! (map-get? compositions { composition-id: composition-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get rights-holder composition)) err-unauthorized)
    (asserts! (<= ownership-percentage u10000) err-invalid-percentage)
    (asserts! (> ownership-percentage u0) err-invalid-params)
    (map-set composition-co-owners
      { composition-id: composition-id, owner: co-owner }
      { ownership-percentage: ownership-percentage, is-active: true }
    )
    (ok true)
  )
)

;; Request a sync license
(define-public (request-license
  (composition-id uint)
  (license-type (string-ascii 20))
  (usage-scope (string-ascii 30))
  (territory (string-ascii 50))
  (duration-blocks uint)
  (is-exclusive bool)
)
  (let
    (
      (composition (unwrap! (map-get? compositions { composition-id: composition-id }) err-not-found))
      (new-license-id (+ (var-get license-counter) u1))
      (end-block (+ stacks-block-height duration-blocks))
      (license-fee (get default-license-fee composition))
      (royalty-percentage (get default-royalty-percentage composition))
    )
    (asserts! (get is-active composition) err-not-found)
    (asserts! (> duration-blocks u0) err-invalid-params)
    
    ;; Check for exclusive license conflicts
    (asserts! 
      (if is-exclusive
        (is-none (check-exclusive-conflict composition-id territory))
        true
      )
      err-exclusive-conflict
    )
    
    (map-set licenses
      { license-id: new-license-id }
      {
        composition-id: composition-id,
        licensee: tx-sender,
        license-type: license-type,
        usage-scope: usage-scope,
        territory: territory,
        start-block: stacks-block-height,
        end-block: end-block,
        license-fee: license-fee,
        royalty-percentage: royalty-percentage,
        is-exclusive: is-exclusive,
        is-approved: false,
        is-paid: false,
        is-active: true,
        request-block: stacks-block-height,
        approval-block: u0
      }
    )
    
    (var-set license-counter new-license-id)
    (ok new-license-id)
  )
)

;; Approve a license request (rights holder only)
(define-public (approve-license (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (composition (unwrap! (map-get? compositions { composition-id: (get composition-id license-data) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get rights-holder composition)) err-unauthorized)
    (asserts! (not (get is-approved license-data)) err-already-exists)
    
    (map-set licenses
      { license-id: license-id }
      (merge license-data { is-approved: true, approval-block: stacks-block-height })
    )
    (ok true)
  )
)

;; Pay for approved license
(define-public (pay-license (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (composition (unwrap! (map-get? compositions { composition-id: (get composition-id license-data) }) err-not-found))
      (payment-amount (get license-fee license-data))
      (platform-fee (calculate-platform-fee payment-amount))
      (net-payment (- payment-amount platform-fee))
    )
    (asserts! (get is-approved license-data) err-license-not-approved)
    (asserts! (not (get is-paid license-data)) err-already-exists)
    (asserts! (is-eq tx-sender (get licensee license-data)) err-unauthorized)
    
    ;; Transfer payment to escrow
    (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
    
    ;; Record escrow
    (map-set escrow-balances
      { license-id: license-id }
      { amount: payment-amount, is-released: false }
    )
    
    ;; Update license status
    (map-set licenses
      { license-id: license-id }
      (merge license-data { is-paid: true })
    )
    
    ;; Initialize usage tracking
    (map-set license-usage
      { license-id: license-id }
      { usage-count: u0, last-usage-block: u0, total-royalties-paid: u0 }
    )
    
    ;; Track exclusive license if applicable
    (if (get is-exclusive license-data)
      (map-set exclusive-licenses
        { composition-id: (get composition-id license-data), territory: (get territory license-data) }
        { license-id: license-id, licensee: tx-sender, end-block: (get end-block license-data) }
      )
      true
    )
    
    (ok true)
  )
)

;; Release payment from escrow to rights holder
(define-public (release-escrow-payment (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (composition (unwrap! (map-get? compositions { composition-id: (get composition-id license-data) }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { license-id: license-id }) err-not-found))
      (payment-amount (get amount escrow))
      (platform-fee (calculate-platform-fee payment-amount))
      (net-payment (- payment-amount platform-fee))
    )
    (asserts! (get is-paid license-data) err-invalid-params)
    (asserts! (not (get is-released escrow)) err-already-exists)
    (asserts! 
      (or 
        (is-eq tx-sender (get rights-holder composition))
        (is-eq tx-sender contract-owner)
      )
      err-unauthorized
    )
    
    ;; Release payment to rights holder
    (try! (as-contract (stx-transfer? net-payment tx-sender (get rights-holder composition))))
    
    ;; Transfer platform fee to contract owner
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    ;; Update escrow status
    (map-set escrow-balances
      { license-id: license-id }
      (merge escrow { is-released: true })
    )
    
    ;; Update earnings
    (update-earnings (get rights-holder composition) net-payment)
    
    (ok true)
  )
)

;; Record license usage
(define-public (record-usage (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (usage-data (unwrap! (map-get? license-usage { license-id: license-id }) err-not-found))
    )
    (asserts! (is-license-valid license-id) err-license-expired)
    (asserts! 
      (or
        (is-eq tx-sender (get licensee license-data))
        (is-eq tx-sender contract-owner)
      )
      err-unauthorized
    )
    
    (map-set license-usage
      { license-id: license-id }
      {
        usage-count: (+ (get usage-count usage-data) u1),
        last-usage-block: stacks-block-height,
        total-royalties-paid: (get total-royalties-paid usage-data)
      }
    )
    (ok true)
  )
)

;; Renew an existing license
(define-public (renew-license (license-id uint) (additional-blocks uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (composition (unwrap! (map-get? compositions { composition-id: (get composition-id license-data) }) err-not-found))
      (renewal-fee (/ (get license-fee license-data) u2))
      (new-end-block (+ (get end-block license-data) additional-blocks))
    )
    (asserts! (is-eq tx-sender (get licensee license-data)) err-unauthorized)
    (asserts! (get is-active license-data) err-not-found)
    (asserts! (> additional-blocks u0) err-invalid-params)
    
    ;; Payment for renewal
    (try! (stx-transfer? renewal-fee tx-sender (get rights-holder composition)))
    
    ;; Update license end block
    (map-set licenses
      { license-id: license-id }
      (merge license-data { end-block: new-end-block })
    )
    
    ;; Update exclusive license if applicable
    (if (get is-exclusive license-data)
      (map-set exclusive-licenses
        { composition-id: (get composition-id license-data), territory: (get territory license-data) }
        { license-id: license-id, licensee: tx-sender, end-block: new-end-block }
      )
      true
    )
    
    ;; Update earnings
    (update-earnings (get rights-holder composition) renewal-fee)
    
    (ok true)
  )
)

;; Terminate a license early
(define-public (terminate-license (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (composition (unwrap! (map-get? compositions { composition-id: (get composition-id license-data) }) err-not-found))
    )
    (asserts! 
      (or
        (is-eq tx-sender (get licensee license-data))
        (is-eq tx-sender (get rights-holder composition))
      )
      err-unauthorized
    )
    
    (map-set licenses
      { license-id: license-id }
      (merge license-data { is-active: false, end-block: stacks-block-height })
    )
    (ok true)
  )
)

;; Update composition status
(define-public (update-composition-status (composition-id uint) (is-active bool))
  (let
    (
      (composition (unwrap! (map-get? compositions { composition-id: composition-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get rights-holder composition)) err-unauthorized)
    (map-set compositions
      { composition-id: composition-id }
      (merge composition { is-active: is-active })
    )
    (ok true)
  )
)

;; Update default licensing terms
(define-public (update-licensing-terms 
  (composition-id uint)
  (new-license-fee uint)
  (new-royalty-percentage uint)
)
  (let
    (
      (composition (unwrap! (map-get? compositions { composition-id: composition-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get rights-holder composition)) err-unauthorized)
    (asserts! (<= new-royalty-percentage u10000) err-invalid-percentage)
    (map-set compositions
      { composition-id: composition-id }
      (merge composition 
        { 
          default-license-fee: new-license-fee,
          default-royalty-percentage: new-royalty-percentage
        }
      )
    )
    (ok true)
  )
)

;; Withdraw earnings (rights holder)
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (earnings (get-rights-holder-earnings tx-sender))
    )
    (asserts! (>= (get pending-balance earnings) amount) err-insufficient-payment)
    (asserts! (> amount u0) err-invalid-params)
    
    (map-set rights-holder-earnings
      { holder: tx-sender }
      {
        total-earned: (get total-earned earnings),
        total-withdrawn: (+ (get total-withdrawn earnings) amount),
        pending-balance: (- (get pending-balance earnings) amount)
      }
    )
    (ok true)
  )
)

;; Admin function to update platform fee
(define-public (set-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percentage u1000) err-invalid-percentage)
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

;; title: sync-rights-manager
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

