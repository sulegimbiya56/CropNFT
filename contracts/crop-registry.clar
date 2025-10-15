;; Crop NFT Registry Smart Contract
;; A comprehensive system for tracking farm produce origin through NFTs

;; Error constants
(define-constant ERR-NOT-AUTHORIZED u1)
(define-constant ERR-NOT-OWNER u2)
(define-constant ERR-INVALID-TOKEN u3)
(define-constant ERR-ALREADY-EXISTS u4)
(define-constant ERR-INVALID-INPUT u5)
(define-constant ERR-BATCH-NOT-FOUND u6)

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-STRING-LENGTH u256)
(define-constant MAX-BATCH-SIZE u1000)

;; Token counter
(define-data-var last-token-id uint u0)
(define-data-var total-supply uint u0)

;; Crop metadata structure
(define-map crop-data
  uint ;; token-id
  {
    crop-type: (string-ascii 64),
    farm-name: (string-ascii 128), 
    farm-location: (string-ascii 256),
    harvest-date: uint,
    batch-id: uint,
    quality-grade: (string-ascii 16),
    organic-certified: bool,
    quantity: uint,
    unit: (string-ascii 16),
    current-location: (string-ascii 256),
    mint-timestamp: uint
  }
)

;; Token ownership mapping
(define-map token-owner
  uint ;; token-id
  principal ;; owner
)

;; Owner's token count
(define-map owner-token-count
  principal ;; owner
  uint ;; count
)

;; Batch information
(define-map batch-info
  uint ;; batch-id
  {
    farm-name: (string-ascii 128),
    batch-size: uint,
    creation-date: uint,
    batch-description: (string-ascii 256)
  }
)

;; Batch token mapping (which tokens belong to which batch)
(define-map batch-tokens
  { batch-id: uint, token-index: uint }
  uint ;; token-id
)

;; Token history for tracking ownership changes
(define-map token-history
  { token-id: uint, history-index: uint }
  {
    previous-owner: principal,
    new-owner: principal,
    transfer-date: uint,
    location-at-transfer: (string-ascii 256)
  }
)

;; History counter for each token
(define-map token-history-count
  uint ;; token-id
  uint ;; count
)

;; Authorization helpers
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-token-owner (token-id uint))
  (is-eq (some tx-sender) (map-get? token-owner token-id))
)

;; Input validation helpers
(define-private (is-valid-string (str (string-ascii 256)))
  (and (> (len str) u0) (<= (len str) MAX-STRING-LENGTH))
)

(define-private (is-valid-batch-size (size uint))
  (and (> size u0) (<= size MAX-BATCH-SIZE))
)

;; Token existence check
(define-private (token-exists (token-id uint))
  (is-some (map-get? token-owner token-id))
)

;; Get next token ID
(define-private (get-next-token-id)
  (+ (var-get last-token-id) u1)
)

;; Update owner token count
(define-private (update-owner-count (owner principal) (delta int))
  (let ((current-count (default-to u0 (map-get? owner-token-count owner))))
    (if (< delta 0)
      (map-set owner-token-count owner (- current-count (to-uint (* delta -1))))
      (map-set owner-token-count owner (+ current-count (to-uint delta)))
    )
  )
)

;; Add token to history
(define-private (add-to-history (token-id uint) (previous-owner principal) (new-owner principal) (location (string-ascii 256)))
  (let 
    (
      (history-count (default-to u0 (map-get? token-history-count token-id)))
      (new-count (+ history-count u1))
    )
    (map-set token-history-count token-id new-count)
    (map-set token-history
      { token-id: token-id, history-index: history-count }
      {
        previous-owner: previous-owner,
        new-owner: new-owner,
        transfer-date: stacks-block-height,
        location-at-transfer: location
      }
    )
  )
)

;; PUBLIC FUNCTIONS

;; Mint a new crop NFT
(define-public (mint-crop
  (crop-type (string-ascii 64))
  (farm-name (string-ascii 128))
  (farm-location (string-ascii 256))
  (harvest-date uint)
  (batch-id uint)
  (quality-grade (string-ascii 16))
  (organic-certified bool)
  (quantity uint)
  (unit (string-ascii 16))
  )
  (let 
    (
      (new-token-id (get-next-token-id))
    )
    ;; Input validation
    (asserts! (> (len crop-type) u0) (err ERR-INVALID-INPUT))
    (asserts! (> (len farm-name) u0) (err ERR-INVALID-INPUT))
    (asserts! (> (len farm-location) u0) (err ERR-INVALID-INPUT))
    (asserts! (> quantity u0) (err ERR-INVALID-INPUT))
    
    ;; Store crop data
    (map-set crop-data new-token-id
      {
        crop-type: crop-type,
        farm-name: farm-name,
        farm-location: farm-location,
        harvest-date: harvest-date,
        batch-id: batch-id,
        quality-grade: quality-grade,
        organic-certified: organic-certified,
        quantity: quantity,
        unit: unit,
        current-location: farm-location,
        mint-timestamp: stacks-block-height
      }
    )
    
    ;; Set ownership
    (map-set token-owner new-token-id tx-sender)
    
    ;; Update counters
    (var-set last-token-id new-token-id)
    (var-set total-supply (+ (var-get total-supply) u1))
    
    ;; Update owner token count
    (update-owner-count tx-sender 1)
    
    ;; Add to history
    (add-to-history new-token-id tx-sender tx-sender farm-location)
    
    (ok new-token-id)
  )
)

;; Transfer crop NFT ownership
(define-public (transfer-crop (token-id uint) (new-owner principal))
  (let 
    (
      (current-owner (unwrap! (map-get? token-owner token-id) (err ERR-INVALID-TOKEN)))
      (crop-info (unwrap! (map-get? crop-data token-id) (err ERR-INVALID-TOKEN)))
    )
    ;; Check ownership
    (asserts! (is-eq tx-sender current-owner) (err ERR-NOT-OWNER))
    
    ;; Update ownership
    (map-set token-owner token-id new-owner)
    
    ;; Update token counts
    (update-owner-count current-owner -1)
    (update-owner-count new-owner 1)
    
    ;; Add to history
    (add-to-history token-id current-owner new-owner (get current-location crop-info))
    
    (ok true)
  )
)

;; Update current location of crop
(define-public (update-crop-location (token-id uint) (new-location (string-ascii 256)))
  (let 
    (
      (crop-info (unwrap! (map-get? crop-data token-id) (err ERR-INVALID-TOKEN)))
    )
    ;; Check ownership
    (asserts! (is-token-owner token-id) (err ERR-NOT-OWNER))
    (asserts! (> (len new-location) u0) (err ERR-INVALID-INPUT))
    
    ;; Update location
    (map-set crop-data token-id
      (merge crop-info { current-location: new-location })
    )
    
    (ok true)
  )
)

;; Set batch information
(define-public (set-batch-info
  (batch-id uint)
  (farm-name (string-ascii 128))
  (batch-size uint)
  (batch-description (string-ascii 256))
  )
  (begin
    ;; Input validation
    (asserts! (> (len farm-name) u0) (err ERR-INVALID-INPUT))
    (asserts! (is-valid-batch-size batch-size) (err ERR-INVALID-INPUT))
    
    ;; Store batch info
    (map-set batch-info batch-id
      {
        farm-name: farm-name,
        batch-size: batch-size,
        creation-date: stacks-block-height,
        batch-description: batch-description
      }
    )
    
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; Get crop metadata
(define-read-only (get-crop-data (token-id uint))
  (map-get? crop-data token-id)
)

;; Get token owner
(define-read-only (get-owner (token-id uint))
  (map-get? token-owner token-id)
)

;; Get last minted token ID
(define-read-only (get-last-token-id)
  (var-get last-token-id)
)

;; Get total supply
(define-read-only (get-total-supply)
  (var-get total-supply)
)

;; Get owner's token count
(define-read-only (get-owner-token-count (owner principal))
  (default-to u0 (map-get? owner-token-count owner))
)

;; Get batch information
(define-read-only (get-batch-info (batch-id uint))
  (map-get? batch-info batch-id)
)

;; Get complete crop information (combines data and ownership)
(define-read-only (get-crop-info (token-id uint))
  (match (map-get? crop-data token-id)
    crop-data-result
    (match (map-get? token-owner token-id)
      owner-result
      (some {
        crop-data: crop-data-result,
        owner: owner-result,
        token-id: token-id
      })
      none
    )
    none
  )
)

;; Get token history count
(define-read-only (get-token-history-count (token-id uint))
  (default-to u0 (map-get? token-history-count token-id))
)

;; Get specific history entry
(define-read-only (get-token-history-entry (token-id uint) (history-index uint))
  (map-get? token-history { token-id: token-id, history-index: history-index })
)

;; Check if token exists
(define-read-only (token-exists-check (token-id uint))
  (token-exists token-id)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-supply: (var-get total-supply),
    last-token-id: (var-get last-token-id),
    contract-owner: CONTRACT-OWNER
  }
)

