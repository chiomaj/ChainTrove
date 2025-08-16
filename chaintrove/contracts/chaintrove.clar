;; Define SIP-009 NFT Trait
(define-trait token-trait
    (
        ;; Transfer token to a specified principal
        (transfer (uint principal principal) (response bool uint))

        ;; Get the owner of the specified token ID
        (get-owner (uint) (response (optional principal) uint))

        ;; Get the last token ID
        (get-last-token-id () (response uint uint))

        ;; Get the token URI
        (get-token-uri (uint) (response (optional (string-utf8 256)) uint))
    )
)

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-not-asset-owner (err u101))
(define-constant err-asset-not-found (err u102))
(define-constant err-offer-not-found (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-platform-paused (err u106))

;; Data Variables
(define-data-var last-asset-id uint u0)
(define-data-var platform-paused bool false)
(define-data-var platform-commission uint u250) ;; 2.5% fee (basis points)

;; Define the NFT
(define-non-fungible-token premium-nft uint)

;; Data Maps
(define-map asset-details 
    uint 
    {
        holder: principal,
        content-url: (string-utf8 256),
        originator: principal
    }
)

(define-map asset-offers 
    uint 
    {
        cost: uint,
        vendor: principal,
        deadline: uint
    }
)

;; Private Functions
(define-private (is-holder (asset-id uint))
    (match (map-get? asset-details asset-id)
        asset-info (is-eq tx-sender (get holder asset-info))
        false
    )    
)

(define-private (transfer-asset (asset-id uint) (from principal) (to principal))
    (let (
        (asset-data (map-get? asset-details asset-id))
    )
        (asserts! (is-some asset-data) err-asset-not-found)
        (try! (nft-transfer? premium-nft asset-id from to))
        (map-set asset-details asset-id 
            (merge (unwrap-panic asset-data)
                   {holder: to}))
        (ok true)
    )
)

(define-private (calculate-commission (cost uint))
    (/ (* cost (var-get platform-commission)) u10000)
)

;; Public Functions

;; SIP009: Transfer token
(define-public (transfer (asset-id uint) (from principal) (to principal))
    (begin
        (asserts! (not (var-get platform-paused)) err-platform-paused)
        (asserts! (is-eq tx-sender from) err-not-asset-owner)
        (asserts! (is-holder asset-id) err-not-asset-owner)
        ;; Ensure the recipient is not the contract owner (optional safety check)
        (asserts! (not (is-eq to contract-admin)) (err u999)) ;; Custom error for invalid recipient
        (transfer-asset asset-id from to)
    )
)

;; NFT Core Functions
(define-public (mint (content-url (string-utf8 256)))
    (let
        ((asset-id (+ (var-get last-asset-id) u1)))
        (asserts! (not (var-get platform-paused)) err-platform-paused)
        ;; Ensure metadata-url is not empty
        (asserts! (> (len content-url) u0) (err u998)) ;; Add custom error for empty metadata-url
        (try! (nft-mint? premium-nft asset-id tx-sender))
        (map-set asset-details asset-id 
            {
                holder: tx-sender,
                content-url: content-url,
                originator: tx-sender
            })
        (var-set last-asset-id asset-id)
        (ok asset-id))
)

;; Marketplace Functions
(define-public (list-token (asset-id uint) (cost uint) (deadline uint))
    (begin
        (asserts! (not (var-get platform-paused)) err-platform-paused)
        (asserts! (> cost u0) err-invalid-amount)
        (asserts! (is-holder asset-id) err-not-asset-owner)
        ;; Ensure expiry is a future block height
        (asserts! (> deadline u0) (err u997)) ;; Add custom error for invalid expiry
        (map-set asset-offers asset-id 
            {
                cost: cost,
                vendor: tx-sender,
                deadline: (+ block-height deadline)
            })
        (ok true))
)

(define-public (unlist-token (asset-id uint))
    (begin
        (asserts! (not (var-get platform-paused)) err-platform-paused)
        (asserts! (is-holder asset-id) err-not-asset-owner)
        (map-delete asset-offers asset-id)
        (ok true))
)

(define-public (buy-token (asset-id uint))
    (let
        (
            (offer (unwrap! (map-get? asset-offers asset-id) err-offer-not-found))
            (cost (get cost offer))
            (vendor (get vendor offer))
            (deadline (get deadline offer))
        )
        (asserts! (not (var-get platform-paused)) err-platform-paused)
        (asserts! (<= block-height deadline) err-offer-not-found)
        (asserts! (>= (stx-get-balance tx-sender) cost) err-insufficient-balance)
        (let
            (
                (commission (calculate-commission cost))
                (vendor-amount (- cost commission))
            )
            (try! (stx-transfer? vendor-amount tx-sender vendor))
            (try! (stx-transfer? commission tx-sender contract-admin))
            (try! (transfer-asset asset-id vendor tx-sender))
            (map-delete asset-offers asset-id)
            (ok true)))
)

;; Read-only Functions
(define-read-only (get-token-metadata (asset-id uint))
    (map-get? asset-details asset-id)
)

(define-read-only (get-token-listing (asset-id uint))
    (map-get? asset-offers asset-id)
)

;; SIP009: Get the owner of the specified token ID
(define-read-only (get-owner (asset-id uint))
    (match (map-get? asset-details asset-id)
        asset-data (ok (some (get holder asset-data)))
        (ok none)
    )
)

;; SIP009: Get the last token ID
(define-read-only (get-last-token-id)
    (ok (var-get last-asset-id))
)

;; SIP009: Get the token URI
(define-read-only (get-token-uri (asset-id uint))
    (match (map-get? asset-details asset-id)
        asset-data (ok (some (get content-url asset-data)))
        (ok none)
    )
)

;; Admin Functions
(define-public (set-marketplace-fee (new-commission uint))
    (begin
        (asserts! (is-eq tx-sender contract-admin) err-admin-only)
        (asserts! (<= new-commission u1000) err-invalid-amount) ;; Max 10% fee
        (var-set platform-commission new-commission)
        (ok true))
)

(define-public (toggle-marketplace-pause)
    (begin
        (asserts! (is-eq tx-sender contract-admin) err-admin-only)
        (var-set platform-paused (not (var-get platform-paused)))
        (ok true))
)

(define-public (update-expiry (asset-id uint) (new-deadline uint))
    (let
        ((offer (unwrap! (map-get? asset-offers asset-id) err-offer-not-found)))
        (asserts! (is-eq tx-sender (get vendor offer)) err-not-asset-owner)
        (map-set asset-offers asset-id 
            (merge offer {deadline: (+ block-height new-deadline)}))
        (ok true))
)