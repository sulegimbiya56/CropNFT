;; Crop NFT Marketplace Smart Contract
;; A marketplace for trading crop NFTs with STX tokens

;; Error constants
(define-constant ERR-NOT-AUTHORIZED u1)
(define-constant ERR-NOT-OWNER u2)
(define-constant ERR-INVALID-TOKEN u3)
(define-constant ERR-LISTING-NOT-FOUND u4)
(define-constant ERR-LISTING-INACTIVE u5)
(define-constant ERR-INSUFFICIENT-FUNDS u6)
(define-constant ERR-INVALID-PRICE u7)
(define-constant ERR-SELF-PURCHASE u8)
(define-constant ERR-TRANSFER-FAILED u9)
(define-constant ERR-INVALID-FEE u10)
(define-constant ERR-ALREADY-EXISTS u11)

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-PRICE u1000000000000) ;; 1,000,000 STX in micro-STX
(define-constant MIN-PRICE u1000) ;; 0.001 STX in micro-STX
(define-constant DEFAULT-MARKETPLACE-FEE u250) ;; 2.5% (250 basis points)
(define-constant MAX-MARKETPLACE-FEE u1000) ;; 10% (1000 basis points)
(define-constant BASIS-POINTS-DIVISOR u10000)

;; Data variables
(define-data-var marketplace-fee uint DEFAULT-MARKETPLACE-FEE) ;; Fee in basis points
(define-data-var total-listings uint u0)
(define-data-var total-sales uint u0)
(define-data-var total-volume uint u0)
(define-data-var marketplace-enabled bool true)

;; Marketplace listing structure
(define-map crop-listings
  uint ;; token-id
  {
    seller: principal,
    price: uint,
    listed-at: uint,
    active: bool,
    expires-at: uint
  }
)

;; Sales history
(define-map sales-history
  { token-id: uint, sale-index: uint }
  {
    seller: principal,
    buyer: principal,
    price: uint,
    sale-date: uint,
    marketplace-fee-paid: uint
  }
)

;; Sale counter for each token
(define-map token-sale-count
  uint ;; token-id
  uint ;; count
)

;; User statistics
(define-map user-stats
  principal
  {
    listings-created: uint,
    sales-made: uint,
    purchases-made: uint,
    total-earned: uint,
    total-spent: uint
  }
)

;; Escrow for failed transactions
(define-map escrow-funds
  principal
  uint
)

;; Authorization helpers
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-marketplace-enabled)
  (var-get marketplace-enabled)
)

;; Price validation
(define-private (is-valid-price (price uint))
  (and (>= price MIN-PRICE) (<= price MAX-PRICE))
)

;; Fee calculation
(define-private (calculate-marketplace-fee (price uint))
  (/ (* price (var-get marketplace-fee)) BASIS-POINTS-DIVISOR)
)

(define-private (calculate-seller-proceeds (price uint))
  (- price (calculate-marketplace-fee price))
)

;; Get user stats or default
(define-private (get-user-stats-or-default (user principal))
  (default-to
    {
      listings-created: u0,
      sales-made: u0,
      purchases-made: u0,
      total-earned: u0,
      total-spent: u0
    }
    (map-get? user-stats user)
  )
)

;; Update user stats
(define-private (update-seller-stats (seller principal) (price uint))
  (let 
    (
      (current-stats (get-user-stats-or-default seller))
      (seller-proceeds (calculate-seller-proceeds price))
    )
    (map-set user-stats seller
      (merge current-stats
        {
          sales-made: (+ (get sales-made current-stats) u1),
          total-earned: (+ (get total-earned current-stats) seller-proceeds)
        }
      )
    )
  )
)

(define-private (update-buyer-stats (buyer principal) (price uint))
  (let ((current-stats (get-user-stats-or-default buyer)))
    (map-set user-stats buyer
      (merge current-stats
        {
          purchases-made: (+ (get purchases-made current-stats) u1),
          total-spent: (+ (get total-spent current-stats) price)
        }
      )
    )
  )
)

(define-private (update-listing-stats (lister principal))
  (let ((current-stats (get-user-stats-or-default lister)))
    (map-set user-stats lister
      (merge current-stats
        { listings-created: (+ (get listings-created current-stats) u1) }
      )
    )
  )
)

;; Add to sales history
(define-private (add-to-sales-history (token-id uint) (seller principal) (buyer principal) (price uint) (fee uint))
  (let 
    (
      (sale-count (default-to u0 (map-get? token-sale-count token-id)))
      (new-count (+ sale-count u1))
    )
    (map-set token-sale-count token-id new-count)
    (map-set sales-history
      { token-id: token-id, sale-index: sale-count }
      {
        seller: seller,
        buyer: buyer,
        price: price,
        sale-date: stacks-block-height,
        marketplace-fee-paid: fee
      }
    )
  )
)

;; PUBLIC FUNCTIONS

;; List a crop NFT for sale
(define-public (list-crop (token-id uint) (price uint) (expires-in-blocks uint))
  (let 
    (
      ;; We assume the crop-registry contract exists and has get-owner function
      (token-owner-result (contract-call? .crop-registry get-owner token-id))
    )
    ;; Validate marketplace is enabled
    (asserts! (is-marketplace-enabled) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate price
    (asserts! (is-valid-price price) (err ERR-INVALID-PRICE))
    
    ;; Check token ownership (mock implementation - in real scenario would call crop-registry)
    (asserts! (is-some token-owner-result) (err ERR-INVALID-TOKEN))
    (asserts! (is-eq (some tx-sender) token-owner-result) (err ERR-NOT-OWNER))
    
    ;; Check if not already listed
    (asserts! (is-none (map-get? crop-listings token-id)) (err ERR-ALREADY-EXISTS))
    
    ;; Create listing
    (map-set crop-listings token-id
      {
        seller: tx-sender,
        price: price,
        listed-at: stacks-block-height,
        active: true,
        expires-at: (+ stacks-block-height expires-in-blocks)
      }
    )
    
    ;; Update statistics
    (var-set total-listings (+ (var-get total-listings) u1))
    (update-listing-stats tx-sender)
    
    (ok token-id)
  )
)

;; Purchase a listed crop NFT
(define-public (purchase-crop (token-id uint))
  (let 
    (
      (listing (unwrap! (map-get? crop-listings token-id) (err ERR-LISTING-NOT-FOUND)))
      (seller (get seller listing))
      (price (get price listing))
      (fee-amount (calculate-marketplace-fee price))
      (seller-proceeds (calculate-seller-proceeds price))
    )
    ;; Validate marketplace is enabled
    (asserts! (is-marketplace-enabled) (err ERR-NOT-AUTHORIZED))
    
    ;; Check listing is active
    (asserts! (get active listing) (err ERR-LISTING-INACTIVE))
    
    ;; Check listing hasn't expired
    (asserts! (<= stacks-block-height (get expires-at listing)) (err ERR-LISTING-INACTIVE))
    
    ;; Prevent self-purchase
    (asserts! (not (is-eq tx-sender seller)) (err ERR-SELF-PURCHASE))
    
    ;; Check buyer has sufficient funds
    (asserts! (>= (stx-get-balance tx-sender) price) (err ERR-INSUFFICIENT-FUNDS))
    
    ;; Transfer STX from buyer to seller
    (unwrap! (stx-transfer? seller-proceeds tx-sender seller) (err ERR-TRANSFER-FAILED))
    
    ;; Transfer marketplace fee to contract owner
    (unwrap! (stx-transfer? fee-amount tx-sender CONTRACT-OWNER) (err ERR-TRANSFER-FAILED))
    
    ;; Transfer NFT ownership (mock - in real scenario would call crop-registry)
    (unwrap! (contract-call? .crop-registry transfer-crop token-id tx-sender) (err ERR-TRANSFER-FAILED))
    
    ;; Remove listing
    (map-delete crop-listings token-id)
    
    ;; Update statistics
    (var-set total-sales (+ (var-get total-sales) u1))
    (var-set total-volume (+ (var-get total-volume) price))
    (update-seller-stats seller price)
    (update-buyer-stats tx-sender price)
    
    ;; Add to sales history
    (add-to-sales-history token-id seller tx-sender price fee-amount)
    
    (ok { buyer: tx-sender, seller: seller, price: price, fee: fee-amount })
  )
)

;; Update listing price
(define-public (update-listing-price (token-id uint) (new-price uint))
  (let 
    (
      (listing (unwrap! (map-get? crop-listings token-id) (err ERR-LISTING-NOT-FOUND)))
    )
    ;; Validate marketplace is enabled
    (asserts! (is-marketplace-enabled) (err ERR-NOT-AUTHORIZED))
    
    ;; Check ownership of listing
    (asserts! (is-eq tx-sender (get seller listing)) (err ERR-NOT-OWNER))
    
    ;; Check listing is active
    (asserts! (get active listing) (err ERR-LISTING-INACTIVE))
    
    ;; Validate new price
    (asserts! (is-valid-price new-price) (err ERR-INVALID-PRICE))
    
    ;; Update listing
    (map-set crop-listings token-id
      (merge listing { price: new-price })
    )
    
    (ok true)
  )
)

;; Cancel a listing
(define-public (cancel-listing (token-id uint))
  (let 
    (
      (listing (unwrap! (map-get? crop-listings token-id) (err ERR-LISTING-NOT-FOUND)))
    )
    ;; Check ownership of listing
    (asserts! (is-eq tx-sender (get seller listing)) (err ERR-NOT-OWNER))
    
    ;; Remove listing
    (map-delete crop-listings token-id)
    
    (ok true)
  )
)

;; Admin function to set marketplace fee
(define-public (set-marketplace-fee (new-fee uint))
  (begin
    ;; Only contract owner can set fee
    (asserts! (is-contract-owner) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate fee is reasonable
    (asserts! (<= new-fee MAX-MARKETPLACE-FEE) (err ERR-INVALID-FEE))
    
    ;; Update fee
    (var-set marketplace-fee new-fee)
    
    (ok true)
  )
)

;; Admin function to enable/disable marketplace
(define-public (set-marketplace-enabled (enabled bool))
  (begin
    ;; Only contract owner can enable/disable
    (asserts! (is-contract-owner) (err ERR-NOT-AUTHORIZED))
    
    ;; Update enabled status
    (var-set marketplace-enabled enabled)
    
    (ok true)
  )
)

;; Emergency function to cancel all listings by admin
(define-public (emergency-cancel-listing (token-id uint))
  (begin
    ;; Only contract owner can emergency cancel
    (asserts! (is-contract-owner) (err ERR-NOT-AUTHORIZED))
    
    ;; Remove listing if it exists
    (map-delete crop-listings token-id)
    
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; Get listing details
(define-read-only (get-listing (token-id uint))
  (map-get? crop-listings token-id)
)

;; Get listing price
(define-read-only (get-listing-price (token-id uint))
  (match (map-get? crop-listings token-id)
    listing (some (get price listing))
    none
  )
)

;; Check if token is listed
(define-read-only (is-listed (token-id uint))
  (match (map-get? crop-listings token-id)
    listing (get active listing)
    false
  )
)

;; Get marketplace statistics
(define-read-only (get-marketplace-stats)
  {
    total-listings: (var-get total-listings),
    total-sales: (var-get total-sales),
    total-volume: (var-get total-volume),
    marketplace-fee: (var-get marketplace-fee),
    marketplace-enabled: (var-get marketplace-enabled)
  }
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

;; Get sales history for a token
(define-read-only (get-token-sales-count (token-id uint))
  (default-to u0 (map-get? token-sale-count token-id))
)

;; Get specific sale from history
(define-read-only (get-sale-history (token-id uint) (sale-index uint))
  (map-get? sales-history { token-id: token-id, sale-index: sale-index })
)

;; Get current marketplace fee
(define-read-only (get-marketplace-fee)
  (var-get marketplace-fee)
)

;; Calculate fees for a given price
(define-read-only (calculate-fees (price uint))
  {
    marketplace-fee: (calculate-marketplace-fee price),
    seller-proceeds: (calculate-seller-proceeds price),
    total-price: price
  }
)

;; Check if marketplace is enabled
(define-read-only (get-marketplace-enabled)
  (var-get marketplace-enabled)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

