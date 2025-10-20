;; RoyaltyVat - NFT Royalty Distribution Smart Contract for Stacks
;; Manages royalty streams and distributes payments to multiple stakeholders

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u200))
(define-constant err-vault-not-found (err u201))
(define-constant err-vault-exists (err u202))
(define-constant err-invalid-share (err u203))
(define-constant err-invalid-stakeholders (err u204))
(define-constant err-not-authorized (err u205))
(define-constant err-insufficient-funds (err u206))
(define-constant err-payment-failed (err u207))
(define-constant err-invalid-payment (err u208))

;; Data Variables
(define-data-var vault-counter uint u0)

;; Data Maps
(define-map royalty-vaults
  uint
  {
    founder: principal,
    project-name: (string-ascii 50),
    enabled: bool
  }
)

(define-map vault-stakeholders
  { vault-id: uint, stakeholder: principal }
  {
    share: uint,
    total-earned: uint
  }
)

(define-map founder-vaults
  { founder: principal, vault-index: uint }
  uint
)

(define-map founder-vault-total
  principal
  uint
)

;; Private Functions
(define-private (extract-share (stakeholder-data { stakeholder: principal, share: uint }))
  (get share stakeholder-data)
)

(define-private (aggregate-shares (stakeholder-data { stakeholder: principal, share: uint }) (accumulated uint))
  (+ accumulated (get share stakeholder-data))
)

(define-private (validate-share-total (stakeholders (list 20 { stakeholder: principal, share: uint })))
  (is-eq (fold aggregate-shares stakeholders u0) u10000)
)

(define-private (register-stakeholder (stakeholder-data { stakeholder: principal, share: uint }) (state { vault-id: uint, success: bool }))
  {
    vault-id: (get vault-id state),
    success: (begin
      (map-set vault-stakeholders
        { vault-id: (get vault-id state), stakeholder: (get stakeholder stakeholder-data) }
        {
          share: (get share stakeholder-data),
          total-earned: u0
        }
      )
      true
    )
  }
)

(define-private (execute-payout 
  (stakeholder-data { stakeholder: principal, share: uint })
  (state { vault-id: uint, payment-amount: uint, payer: principal, success: bool })
)
  (let
    (
      (stakeholder-address (get stakeholder stakeholder-data))
      (share-percentage (get share stakeholder-data))
      (payout-amount (compute-payout (get payment-amount state) share-percentage))
      (existing-data (default-to 
        { share: u0, total-earned: u0 }
        (fetch-stakeholder-data (get vault-id state) stakeholder-address)
      ))
    )
    {
      vault-id: (get vault-id state),
      payment-amount: (get payment-amount state),
      payer: (get payer state),
      success: (if (> payout-amount u0)
        (match (stx-transfer? payout-amount (get payer state) stakeholder-address)
          transferred (begin
            (map-set vault-stakeholders
              { vault-id: (get vault-id state), stakeholder: stakeholder-address }
              {
                share: share-percentage,
                total-earned: (+ (get total-earned existing-data) payout-amount)
              }
            )
            true
          )
          failure false
        )
        true
      )
    }
  )
)

;; Read-Only Functions
(define-read-only (fetch-vault (vault-id uint))
  (map-get? royalty-vaults vault-id)
)

(define-read-only (fetch-stakeholder-data (vault-id uint) (stakeholder principal))
  (map-get? vault-stakeholders { vault-id: vault-id, stakeholder: stakeholder })
)

(define-read-only (fetch-founder-vault (founder principal) (vault-index uint))
  (map-get? founder-vaults { founder: founder, vault-index: vault-index })
)

(define-read-only (fetch-founder-vault-total (founder principal))
  (default-to u0 (map-get? founder-vault-total founder))
)

(define-read-only (fetch-vault-counter)
  (var-get vault-counter)
)

(define-read-only (compute-payout (payment-amount uint) (share-percentage uint))
  (/ (* payment-amount share-percentage) u10000)
)

;; Public Functions
(define-public (establish-vault 
  (project-name (string-ascii 50))
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
  (let
    (
      (vault-id (var-get vault-counter))
      (founder tx-sender)
      (founder-count (fetch-founder-vault-total founder))
    )
    ;; Validate stakeholders list is not empty
    (asserts! (> (len stakeholders) u0) err-invalid-stakeholders)
    
    ;; Validate shares sum to 100% (10000 basis points)
    (asserts! (validate-share-total stakeholders) err-invalid-share)
    
    ;; Create the vault
    (map-set royalty-vaults vault-id
      {
        founder: founder,
        project-name: project-name,
        enabled: true
      }
    )
    
    ;; Register all stakeholders
    (fold register-stakeholder stakeholders { vault-id: vault-id, success: true })
    
    ;; Track founder's vaults
    (map-set founder-vaults
      { founder: founder, vault-index: founder-count }
      vault-id
    )
    
    (map-set founder-vault-total founder (+ founder-count u1))
    
    ;; Increment counter
    (var-set vault-counter (+ vault-id u1))
    
    (ok vault-id)
  )
)

(define-public (process-royalty-payment
  (vault-id uint)
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
  (let
    (
      (vault (unwrap! (fetch-vault vault-id) err-vault-not-found))
      (payment-amount (stx-get-balance tx-sender))
    )
    ;; Validate vault exists and is enabled
    (asserts! (get enabled vault) err-vault-not-found)
    
    ;; Validate payment amount
    (asserts! (> payment-amount u0) err-invalid-payment)
    
    ;; Validate shares
    (asserts! (validate-share-total stakeholders) err-invalid-share)
    
    ;; Execute payouts
    (ok (get success (fold execute-payout 
      stakeholders 
      { vault-id: vault-id, payment-amount: payment-amount, payer: tx-sender, success: true }
    )))
  )
)

(define-public (process-royalty-payment-fixed
  (vault-id uint)
  (payment-amount uint)
  (stakeholders (list 20 { stakeholder: principal, share: uint }))
)
  (let
    (
      (vault (unwrap! (fetch-vault vault-id) err-vault-not-found))
    )
    ;; Validate vault exists and is enabled
    (asserts! (get enabled vault) err-vault-not-found)
    
    ;; Validate payment amount
    (asserts! (> payment-amount u0) err-invalid-payment)
    
    ;; Validate sender has sufficient balance
    (asserts! (>= (stx-get-balance tx-sender) payment-amount) err-insufficient-funds)
    
    ;; Validate shares
    (asserts! (validate-share-total stakeholders) err-invalid-share)
    
    ;; Execute payouts
    (ok (get success (fold execute-payout 
      stakeholders 
      { vault-id: vault-id, payment-amount: payment-amount, payer: tx-sender, success: true }
    )))
  )
)

(define-public (toggle-vault-status (vault-id uint))
  (let
    (
      (vault (unwrap! (fetch-vault vault-id) err-vault-not-found))
    )
    ;; Only founder can toggle
    (asserts! (is-eq tx-sender (get founder vault)) err-not-authorized)
    
    (ok (map-set royalty-vaults vault-id
      (merge vault { enabled: (not (get enabled vault)) })
    ))
  )
)

(define-public (modify-stakeholder-share
  (vault-id uint)
  (stakeholder principal)
  (updated-share uint)
)
  (let
    (
      (vault (unwrap! (fetch-vault vault-id) err-vault-not-found))
      (stakeholder-data (unwrap! (fetch-stakeholder-data vault-id stakeholder) err-vault-not-found))
    )
    ;; Only founder can modify
    (asserts! (is-eq tx-sender (get founder vault)) err-not-authorized)
    
    ;; Validate share
    (asserts! (<= updated-share u10000) err-invalid-share)
    
    (ok (map-set vault-stakeholders
      { vault-id: vault-id, stakeholder: stakeholder }
      (merge stakeholder-data { share: updated-share })
    ))
  )
)