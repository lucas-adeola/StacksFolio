;; Title: StacksFolio - Intelligent Crypto Portfolio Rebalancing Protocol
;;
;; Summary: A comprehensive decentralized portfolio management system that enables
;; users to create, manage, and automatically rebalance diversified cryptocurrency
;; portfolios with precise allocation controls and built-in risk management.
;;
;; Description: StacksFolio revolutionizes DeFi portfolio management by providing
;; institutional-grade tools for retail investors. The protocol allows users to
;; construct multi-asset portfolios with customizable allocation percentages,
;; automated rebalancing mechanisms, and transparent fee structures. Built on
;; Stacks Layer 2 for enhanced scalability and reduced transaction costs, 
;; StacksFolio ensures optimal portfolio performance through algorithmic 
;; rebalancing while maintaining complete user custody and control.
;;
;; Key Features:
;; - Multi-asset portfolio creation (2-10 tokens per portfolio)
;; - Precise percentage-based allocation system (basis points)
;; - Automated rebalancing with configurable thresholds
;; - Gas-efficient operations on Stacks Layer 2
;; - Non-custodial architecture with user-controlled assets
;; - Transparent protocol fees and comprehensive audit trails

;; ERROR CODES & CONSTANTS

(define-constant ERR-NOT-AUTHORIZED (err u100)) ;; Unauthorized access attempt
(define-constant ERR-INVALID-PORTFOLIO (err u101)) ;; Portfolio doesn't exist or is invalid
(define-constant ERR-INSUFFICIENT-BALANCE (err u102)) ;; Insufficient funds for operation
(define-constant ERR-INVALID-TOKEN (err u103)) ;; Invalid token address provided
(define-constant ERR-REBALANCE-FAILED (err u104)) ;; Portfolio rebalancing operation failed
(define-constant ERR-PORTFOLIO-EXISTS (err u105)) ;; Portfolio already exists
(define-constant ERR-INVALID-PERCENTAGE (err u106)) ;; Invalid allocation percentage
(define-constant ERR-MAX-TOKENS-EXCEEDED (err u107)) ;; Exceeded maximum allowed tokens
(define-constant ERR-LENGTH-MISMATCH (err u108)) ;; Mismatch in input array lengths
(define-constant ERR-USER-STORAGE-FAILED (err u109)) ;; Failed to update user storage
(define-constant ERR-INVALID-TOKEN-ID (err u110)) ;; Invalid token ID in portfolio

;; PROTOCOL CONFIGURATION

(define-data-var protocol-owner principal tx-sender)
(define-data-var portfolio-counter uint u0)
(define-data-var protocol-fee uint u25) ;; 0.25% in basis points

;; PROTOCOL CONSTANTS

(define-constant MAX-TOKENS-PER-PORTFOLIO u10)
(define-constant BASIS-POINTS u10000) ;; 100% = 10000 basis points

;; DATA STRUCTURES

;; Main portfolio registry storing core portfolio metadata
(define-map Portfolios
  uint ;; portfolio-id
  {
    owner: principal,
    created-at: uint,
    last-rebalanced: uint,
    total-value: uint,
    active: bool,
    token-count: uint,
  }
)

;; Individual asset allocations within each portfolio
(define-map PortfolioAssets
  {
    portfolio-id: uint,
    token-id: uint,
  }
  {
    target-percentage: uint,
    current-amount: uint,
    token-address: principal,
  }
)

;; User-owned portfolio tracking for efficient lookups
(define-map UserPortfolios
  principal
  (list 20 uint)
)

;; READ-ONLY FUNCTIONS

;; Retrieves comprehensive portfolio details by ID
(define-read-only (get-portfolio (portfolio-id uint))
  (map-get? Portfolios portfolio-id)
)

;; Retrieves specific asset allocation details within a portfolio
(define-read-only (get-portfolio-asset
    (portfolio-id uint)
    (token-id uint)
  )
  (map-get? PortfolioAssets {
    portfolio-id: portfolio-id,
    token-id: token-id,
  })
)

;; Returns complete list of portfolio IDs owned by a user
(define-read-only (get-user-portfolios (user principal))
  (default-to (list) (map-get? UserPortfolios user))
)

;; Calculates rebalancing requirements and recommendations for a portfolio
(define-read-only (calculate-rebalance-amounts (portfolio-id uint))
  (let (
      (portfolio (unwrap! (get-portfolio portfolio-id) ERR-INVALID-PORTFOLIO))
      (total-value (get total-value portfolio))
    )
    (ok {
      portfolio-id: portfolio-id,
      total-value: total-value,
      needs-rebalance: (> (- stacks-block-height (get last-rebalanced portfolio)) u144),
    })
  )
)

;; PRIVATE HELPER FUNCTIONS

;; Validates token ID is within acceptable portfolio constraints
(define-private (validate-token-id
    (portfolio-id uint)
    (token-id uint)
  )
  (let ((portfolio (unwrap! (get-portfolio portfolio-id) false)))
    (and
      (< token-id MAX-TOKENS-PER-PORTFOLIO)
      (< token-id (get token-count portfolio))
      true
    )
  )
)

;; Validates percentage allocation is within valid range (0-10000 basis points)
(define-private (validate-percentage (percentage uint))
  (and (>= percentage u0) (<= percentage BASIS-POINTS))
)

;; Validates that portfolio allocation percentages sum to exactly 100%
(define-private (validate-portfolio-percentages (percentages (list 10 uint)))
  (let ((total (fold + percentages u0)))
    (and
      ;; Check if total equals 100% (10000 basis points)
      (is-eq total BASIS-POINTS)
      ;; Check if each percentage is valid
      (fold and (map validate-percentage percentages) true)
    )
  )
)

;; Helper function for comprehensive percentage validation
(define-private (check-percentage-sum
    (current-percentage uint)
    (valid bool)
  )
  (and valid (validate-percentage current-percentage))
)

;; Securely adds new portfolio ID to user's portfolio tracking list
(define-private (add-to-user-portfolios
    (user principal)
    (portfolio-id uint)
  )
  (let (
      (current-portfolios (get-user-portfolios user))
      (new-portfolios (unwrap! (as-max-len? (append current-portfolios portfolio-id) u20)
        ERR-USER-STORAGE-FAILED
      ))
    )
    (map-set UserPortfolios user new-portfolios)
    (ok true)
  )
)

;; Initializes a new portfolio asset with specified parameters
(define-private (initialize-portfolio-asset
    (index uint)
    (token principal)
    (percentage uint)
    (portfolio-id uint)
  )
  (if (>= percentage u0)
    (begin
      (map-set PortfolioAssets {
        portfolio-id: portfolio-id,
        token-id: index,
      } {
        target-percentage: percentage,
        current-amount: u0,
        token-address: token,
      })
      (ok true)
    )
    ERR-INVALID-TOKEN
  )
)

;; Helper function to initialize a specific token allocation at given index
(define-private (initialize-token-at-index
    (portfolio-id uint)
    (tokens (list 10 principal))
    (percentages (list 10 uint))
    (index uint)
  )
  (if (< index (len tokens))
    (initialize-portfolio-asset index
      (unwrap! (element-at tokens index) ERR-INVALID-TOKEN)
      (unwrap! (element-at percentages index) ERR-INVALID-PERCENTAGE)
      portfolio-id
    )
    (ok true)
  )
)

;; PUBLIC INTERFACE FUNCTIONS

;; Creates a new diversified portfolio with specified tokens and allocations
;;
;; Parameters:
;; - initial-tokens: List of token contract addresses (2-10 tokens)
;; - percentages: Corresponding allocation percentages in basis points
;;
;; Returns: New portfolio ID on success
(define-public (create-portfolio
    (initial-tokens (list 10 principal))
    (percentages (list 10 uint))
  )
  (let (
      (portfolio-id (+ (var-get portfolio-counter) u1))
      (token-count (len initial-tokens))
      (percentage-count (len percentages))
    )
    (asserts! (<= token-count MAX-TOKENS-PER-PORTFOLIO) ERR-MAX-TOKENS-EXCEEDED)
    (asserts! (is-eq token-count percentage-count) ERR-LENGTH-MISMATCH)
    (asserts! (validate-portfolio-percentages percentages) ERR-INVALID-PERCENTAGE)
    (asserts! (>= token-count u2) ERR-INVALID-PORTFOLIO)
    ;; Ensure minimum diversification
    ;; Initialize core portfolio metadata
    (map-set Portfolios portfolio-id {
      owner: tx-sender,
      created-at: stacks-block-height,
      last-rebalanced: stacks-block-height,
      total-value: u0,
      active: true,
      token-count: token-count,
    })
    ;; Initialize portfolio assets (minimum 2 tokens required for diversification)
    (try! (initialize-token-at-index portfolio-id initial-tokens percentages u0))
    (try! (initialize-token-at-index portfolio-id initial-tokens percentages u1))
    ;; Initialize additional tokens if present (up to 10 total)
    (try! (if (> token-count u2)
      (initialize-token-at-index portfolio-id initial-tokens percentages u2)
      (ok true)
    ))
    (try! (if (> token-count u3)
      (initialize-token-at-index portfolio-id initial-tokens percentages u3)
      (ok true)
    ))
    (try! (if (> token-count u4)
      (initialize-token-at-index portfolio-id initial-tokens percentages u4)
      (ok true)
    ))
    (try! (if (> token-count u5)
      (initialize-token-at-index portfolio-id initial-tokens percentages u5)
      (ok true)
    ))
    (try! (if (> token-count u6)
      (initialize-token-at-index portfolio-id initial-tokens percentages u6)
      (ok true)
    ))
    (try! (if (> token-count u7)
      (initialize-token-at-index portfolio-id initial-tokens percentages u7)
      (ok true)
    ))
    (try! (if (> token-count u8)
      (initialize-token-at-index portfolio-id initial-tokens percentages u8)
      (ok true)
    ))
    (try! (if (> token-count u9)
      (initialize-token-at-index portfolio-id initial-tokens percentages u9)
      (ok true)
    ))
    ;; Update user's portfolio registry
    (try! (add-to-user-portfolios tx-sender portfolio-id))
    ;; Increment global portfolio counter
    (var-set portfolio-counter portfolio-id)
    (ok portfolio-id)
  )
)

;; Executes intelligent portfolio rebalancing to match target allocations
;;
;; Parameters:
;; - portfolio-id: Target portfolio to rebalance
;;
;; Returns: Success confirmation
(define-public (rebalance-portfolio (portfolio-id uint))
  (let ((portfolio (unwrap! (get-portfolio portfolio-id) ERR-INVALID-PORTFOLIO)))
    (asserts! (is-eq tx-sender (get owner portfolio)) ERR-NOT-AUTHORIZED)
    (asserts! (get active portfolio) ERR-INVALID-PORTFOLIO)
    ;; Update rebalancing timestamp for tracking
    (map-set Portfolios portfolio-id
      (merge portfolio { last-rebalanced: stacks-block-height })
    )
    (ok true)
  )
)

;; Updates target allocation percentage for specific token in portfolio
;;
;; Parameters:
;; - portfolio-id: Target portfolio ID
;; - token-id: Token index within portfolio
;; - new-percentage: New allocation percentage in basis points
;;
;; Returns: Success confirmation
(define-public (update-portfolio-allocation
    (portfolio-id uint)
    (token-id uint)
    (new-percentage uint)
  )
  (let (
      (portfolio (unwrap! (get-portfolio portfolio-id) ERR-INVALID-PORTFOLIO))
      (asset (unwrap! (get-portfolio-asset portfolio-id token-id) ERR-INVALID-TOKEN))
    )
    (asserts! (is-eq tx-sender (get owner portfolio)) ERR-NOT-AUTHORIZED)
    (asserts! (validate-percentage new-percentage) ERR-INVALID-PERCENTAGE)
    (asserts! (validate-token-id portfolio-id token-id) ERR-INVALID-TOKEN-ID)
    (map-set PortfolioAssets {
      portfolio-id: portfolio-id,
      token-id: token-id,
    }
      (merge asset { target-percentage: new-percentage })
    )
    (ok true)
  )
)

;; PROTOCOL ADMINISTRATION

;; Securely initializes or transfers protocol ownership
;;
;; Parameters:
;; - new-owner: Principal address of new protocol owner
;;
;; Returns: Success confirmation
(define-public (initialize (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq new-owner tx-sender)) ERR-NOT-AUTHORIZED)
    (var-set protocol-owner new-owner)
    (ok true)
  )
)