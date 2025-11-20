;; Fractional Home Ownership Platform
;; A decentralized platform for fractional real estate ownership

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-percentage (err u105))
(define-constant err-property-inactive (err u106))
(define-constant err-transfer-failed (err u107))
(define-constant err-no-shares (err u108))
(define-constant err-invalid-price (err u109))
(define-constant err-sale-not-active (err u110))

;; Data Variables
(define-data-var property-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)

;; Data Maps
(define-map properties
  uint
  {
    owner: principal,
    address: (string-ascii 256),
    total-value: uint,
    total-shares: uint,
    available-shares: uint,
    price-per-share: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map ownership
  {property-id: uint, owner: principal}
  {shares: uint, purchased-at: uint}
)

(define-map share-listings
  {property-id: uint, seller: principal}
  {shares: uint, price-per-share: uint, is-active: bool}
)

(define-map property-revenue
  uint
  {total-revenue: uint, distributed: uint, last-distribution: uint}
)

(define-map revenue-claims
  {property-id: uint, owner: principal}
  uint
)

(define-map total-shares-by-owner
  principal
  uint
)

;; Read-only functions
(define-read-only (get-property (property-id uint))
  (map-get? properties property-id)
)

(define-read-only (get-ownership (property-id uint) (owner principal))
  (map-get? ownership {property-id: property-id, owner: owner})
)

(define-read-only (get-share-listing (property-id uint) (seller principal))
  (map-get? share-listings {property-id: property-id, seller: seller})
)

(define-read-only (get-property-revenue (property-id uint))
  (map-get? property-revenue property-id)
)

(define-read-only (get-unclaimed-revenue (property-id uint) (owner principal))
  (let (
    (ownership-data (unwrap! (get-ownership property-id owner) (err err-not-found)))
    (revenue-data (default-to {total-revenue: u0, distributed: u0, last-distribution: u0}
                   (map-get? property-revenue property-id)))
    (claimed (default-to u0 (map-get? revenue-claims {property-id: property-id, owner: owner})))
    (property-data (unwrap! (get-property property-id) (err err-not-found)))
    (share-percentage (/ (* (get shares ownership-data) u10000) (get total-shares property-data)))
    (entitled-amount (/ (* (get total-revenue revenue-data) share-percentage) u10000))
  )
    (ok (- entitled-amount claimed))
  )
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

;; Private functions
(define-private (calculate-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u10000)
)

;; Public functions
(define-public (create-property 
  (address (string-ascii 256))
  (total-value uint)
  (total-shares uint)
  (price-per-share uint))
  (let (
    (property-id (+ (var-get property-nonce) u1))
  )
    (asserts! (> total-value u0) err-invalid-price)
    (asserts! (> total-shares u0) err-invalid-percentage)
    (asserts! (> price-per-share u0) err-invalid-price)
    
    (map-set properties property-id {
      owner: tx-sender,
      address: address,
      total-value: total-value,
      total-shares: total-shares,
      available-shares: total-shares,
      price-per-share: price-per-share,
      is-active: true,
      created-at: block-height
    })
    
    (var-set property-nonce property-id)
    (ok property-id)
  )
)

(define-public (purchase-shares (property-id uint) (shares uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
    (total-cost (* shares (get price-per-share property)))
    (fee (calculate-fee total-cost))
    (seller-amount (- total-cost fee))
    (current-ownership (default-to {shares: u0, purchased-at: u0}
                        (get-ownership property-id tx-sender)))
  )
    (asserts! (get is-active property) err-property-inactive)
    (asserts! (<= shares (get available-shares property)) err-insufficient-funds)
    (asserts! (> shares u0) err-no-shares)
    
    ;; Transfer payment to property owner
    (try! (stx-transfer? seller-amount tx-sender (get owner property)))
    
    ;; Transfer fee to contract owner
    (try! (stx-transfer? fee tx-sender contract-owner))
    
    ;; Update property shares
    (map-set properties property-id
      (merge property {available-shares: (- (get available-shares property) shares)})
    )
    
    ;; Update ownership
    (map-set ownership {property-id: property-id, owner: tx-sender}
      {shares: (+ (get shares current-ownership) shares),
       purchased-at: block-height}
    )
    
    ;; Update total shares by owner
    (map-set total-shares-by-owner tx-sender
      (+ shares (default-to u0 (map-get? total-shares-by-owner tx-sender)))
    )
    
    (ok true)
  )
)

(define-public (list-shares-for-sale 
  (property-id uint)
  (shares uint)
  (price-per-share uint))
  (let (
    (ownership-data (unwrap! (get-ownership property-id tx-sender) err-not-found))
    (property (unwrap! (get-property property-id) err-not-found))
  )
    (asserts! (get is-active property) err-property-inactive)
    (asserts! (>= (get shares ownership-data) shares) err-insufficient-funds)
    (asserts! (> shares u0) err-no-shares)
    (asserts! (> price-per-share u0) err-invalid-price)
    
    (ok (map-set share-listings {property-id: property-id, seller: tx-sender}
      {shares: shares, price-per-share: price-per-share, is-active: true}
    ))
  )
)

(define-public (buy-listed-shares (property-id uint) (seller principal) (shares uint))
  (let (
    (listing (unwrap! (get-share-listing property-id seller) err-not-found))
    (seller-ownership (unwrap! (get-ownership property-id seller) err-not-found))
    (total-cost (* shares (get price-per-share listing)))
    (fee (calculate-fee total-cost))
    (seller-amount (- total-cost fee))
    (buyer-ownership (default-to {shares: u0, purchased-at: u0}
                      (get-ownership property-id tx-sender)))
  )
    (asserts! (get is-active listing) err-sale-not-active)
    (asserts! (<= shares (get shares listing)) err-insufficient-funds)
    (asserts! (> shares u0) err-no-shares)
    
    ;; Transfer payment to seller
    (try! (stx-transfer? seller-amount tx-sender seller))
    
    ;; Transfer fee to contract owner
    (try! (stx-transfer? fee tx-sender contract-owner))
    
    ;; Update seller ownership
    (map-set ownership {property-id: property-id, owner: seller}
      (merge seller-ownership {shares: (- (get shares seller-ownership) shares)})
    )
    
    ;; Update buyer ownership
    (map-set ownership {property-id: property-id, owner: tx-sender}
      {shares: (+ (get shares buyer-ownership) shares),
       purchased-at: block-height}
    )
    
    ;; Update or remove listing
    (if (is-eq shares (get shares listing))
      (map-set share-listings {property-id: property-id, seller: seller}
        (merge listing {is-active: false}))
      (map-set share-listings {property-id: property-id, seller: seller}
        (merge listing {shares: (- (get shares listing) shares)}))
    )
    
    (ok true)
  )
)

(define-public (cancel-listing (property-id uint))
  (let (
    (listing (unwrap! (get-share-listing property-id tx-sender) err-not-found))
  )
    (asserts! (get is-active listing) err-sale-not-active)
    (ok (map-set share-listings {property-id: property-id, seller: tx-sender}
      (merge listing {is-active: false})
    ))
  )
)

(define-public (distribute-revenue (property-id uint) (amount uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
    (revenue-data (default-to {total-revenue: u0, distributed: u0, last-distribution: u0}
                   (map-get? property-revenue property-id)))
  )
    (asserts! (is-eq tx-sender (get owner property)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-price)
    
    (map-set property-revenue property-id {
      total-revenue: (+ (get total-revenue revenue-data) amount),
      distributed: (get distributed revenue-data),
      last-distribution: block-height
    })
    
    (ok true)
  )
)

(define-public (claim-revenue (property-id uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
    (ownership-data (unwrap! (get-ownership property-id tx-sender) err-not-found))
    (revenue-data (default-to {total-revenue: u0, distributed: u0, last-distribution: u0}
                   (map-get? property-revenue property-id)))
    (claimed (default-to u0 (map-get? revenue-claims {property-id: property-id, owner: tx-sender})))
    (share-percentage (/ (* (get shares ownership-data) u10000) (get total-shares property)))
    (entitled-amount (/ (* (get total-revenue revenue-data) share-percentage) u10000))
    (unclaimed (- entitled-amount claimed))
    (current-claimed (default-to u0 
                      (map-get? revenue-claims {property-id: property-id, owner: tx-sender})))
  )
    (asserts! (> unclaimed u0) err-insufficient-funds)
    
    ;; Transfer revenue to owner
    (try! (stx-transfer? unclaimed (get owner property) tx-sender))
    
    ;; Update claimed amount
    (map-set revenue-claims {property-id: property-id, owner: tx-sender}
      (+ current-claimed unclaimed)
    )
    
    (ok unclaimed)
  )
)

(define-public (toggle-property-status (property-id uint))
  (let (
    (property (unwrap! (get-property property-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner property)) err-unauthorized)
    
    (ok (map-set properties property-id
      (merge property {is-active: (not (get is-active property))})
    ))
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-percentage) ;; Max 10%
    (ok (var-set platform-fee-percentage new-fee))
  )
)