;; delegatable-governance-token
;; A fungible governance token implementing vote delegation, historical checkpoint tracking,
;; and comprehensive token management features including transfers, allowances, minting, and burning

;; Error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-ALREADY-DELEGATED (err u103))
(define-constant ERR-SELF-DELEGATION (err u104))
(define-constant ERR-INVALID-RECIPIENT (err u105))
(define-constant ERR-INVALID-SPENDER (err u106))
(define-constant ERR-INSUFFICIENT-ALLOWANCE (err u107))
(define-constant ERR-INVALID-BLOCK (err u108))
(define-constant ERR-CONTRACT-PAUSED (err u999))
(define-constant ERR-INVALID-INPUT (err u109))

;; Contract configuration
(define-constant contract-deployer tx-sender)
(define-constant max-decimals-allowed u18)
(define-constant max-token-supply u340282366920938463463374607431768211455)
(define-constant zero-address 'SP000000000000000000002Q6VF78)

;; Fungible token definition
(define-fungible-token governance-token)

;; Token metadata storage
(define-data-var governance-token-name (string-ascii 32) "GovernanceToken")
(define-data-var governance-token-symbol (string-ascii 10) "GOV")
(define-data-var governance-token-decimals uint u6)
(define-data-var governance-token-metadata-uri (optional (string-utf8 256)) none)
(define-data-var contract-is-paused bool false)

;; Voting delegation storage
(define-map voting-power-delegates principal principal)
(define-map delegated-vote-count principal uint)

;; Historical voting power tracking
(define-map voting-power-checkpoints 
  {account-address: principal, checkpoint-index: uint} 
  {block-height: uint, vote-weight: uint})
(define-map checkpoint-count principal uint)

;; Token spending permissions
(define-map transfer-allowances {token-owner: principal, approved-spender: principal} uint)

;; Input validation: string not empty
(define-private (is-string-valid (input-string (string-ascii 32)))
  (> (len input-string) u0))

;; Input validation: symbol not empty
(define-private (is-symbol-valid (input-symbol (string-ascii 10)))
  (> (len input-symbol) u0))

;; Input validation: decimals within acceptable range
(define-private (is-decimals-valid (decimals-value uint))
  (<= decimals-value max-decimals-allowed))

;; Input validation: principal is not zero address
(define-private (is-principal-valid (address-to-check principal))
  (not (is-eq address-to-check zero-address)))

;; Input validation: URI length if provided
(define-private (is-uri-valid (uri-value (optional (string-utf8 256))))
  (match uri-value
    provided-uri (and (> (len provided-uri) u0) (<= (len provided-uri) u256))
    true))

;; Input validation: amount is positive and within limits
(define-private (is-amount-valid (amount-value uint))
  (and (> amount-value u0) (<= amount-value max-token-supply)))

;; Retrieve token name
(define-read-only (get-name)
  (ok (var-get governance-token-name)))

;; Retrieve token symbol
(define-read-only (get-symbol)
  (ok (var-get governance-token-symbol)))

;; Retrieve token decimals
(define-read-only (get-decimals)
  (ok (var-get governance-token-decimals)))

;; Retrieve circulating token supply
(define-read-only (get-total-supply)
  (ok (ft-get-supply governance-token)))

;; Retrieve token metadata URI
(define-read-only (get-token-uri)
  (ok (var-get governance-token-metadata-uri)))

;; Retrieve account token balance
(define-read-only (get-balance (account-address principal))
  (ok (ft-get-balance governance-token account-address)))

;; Check if contract operations are paused
(define-read-only (is-paused)
  (ok (var-get contract-is-paused)))

;; Retrieve current voting delegate for an account
(define-read-only (get-delegate (account-address principal))
  (ok (default-to account-address (map-get? voting-power-delegates account-address))))

;; Retrieve current delegated voting power for an account
(define-read-only (get-current-votes (account-address principal))
  (ok (default-to u0 (map-get? delegated-vote-count account-address))))

;; Retrieve spending allowance between owner and spender
(define-read-only (get-allowance (token-owner principal) (approved-spender principal))
  (ok (default-to u0 (map-get? transfer-allowances {token-owner: token-owner, approved-spender: approved-spender}))))

;; Retrieve number of checkpoints for an account
(define-read-only (get-num-checkpoints (account-address principal))
  (ok (default-to u0 (map-get? checkpoint-count account-address))))

;; Retrieve specific checkpoint data for an account
(define-read-only (get-checkpoint (account-address principal) (checkpoint-index uint))
  (ok (map-get? voting-power-checkpoints {account-address: account-address, checkpoint-index: checkpoint-index})))

;; Check if account has delegated to another address
(define-read-only (has-delegated (account-address principal))
  (let ((current-delegate-address (default-to account-address (map-get? voting-power-delegates account-address))))
    (ok (not (is-eq account-address current-delegate-address)))))

;; Helper to retrieve checkpoint data with default values
(define-read-only (get-checkpoint-data (account-address principal) (checkpoint-index uint))
  (default-to 
    {block-height: u0, vote-weight: u0}
    (map-get? voting-power-checkpoints {account-address: account-address, checkpoint-index: checkpoint-index})))

;; Retrieve historical voting power at specific block height
(define-read-only (get-prior-votes (account-address principal) (target-block-height uint))
  (let ((total-checkpoints (default-to u0 (map-get? checkpoint-count account-address))))
    (if (is-eq total-checkpoints u0)
      (ok u0)
      (let ((latest-checkpoint-data (get-checkpoint-data account-address (- total-checkpoints u1))))
        (if (<= (get block-height latest-checkpoint-data) target-block-height)
          (ok (get vote-weight latest-checkpoint-data))
          (ok u0))))))

;; Retrieve comprehensive account information
(define-read-only (get-account-info (account-address principal))
  (ok {
    balance: (ft-get-balance governance-token account-address),
    delegate: (default-to account-address (map-get? voting-power-delegates account-address)),
    votes: (default-to u0 (map-get? delegated-vote-count account-address)),
    checkpoints: (default-to u0 (map-get? checkpoint-count account-address))
  }))

;; Retrieve comprehensive contract information
(define-read-only (get-contract-info)
  (ok {
    name: (var-get governance-token-name),
    symbol: (var-get governance-token-symbol),
    decimals: (var-get governance-token-decimals),
    total-supply: (ft-get-supply governance-token),
    paused: (var-get contract-is-paused),
    owner: contract-deployer
  }))

;; Initialize token with metadata and initial supply
(define-public (initialize (initial-token-supply uint) (token-name (string-ascii 32)) (token-symbol (string-ascii 10)) (token-decimals uint) (metadata-uri (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (ft-get-supply governance-token) u0) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> initial-token-supply u0) ERR-INVALID-AMOUNT)
    (asserts! (is-string-valid token-name) ERR-INVALID-INPUT)
    (asserts! (is-symbol-valid token-symbol) ERR-INVALID-INPUT)
    (asserts! (is-decimals-valid token-decimals) ERR-INVALID-INPUT)
    (asserts! (is-uri-valid metadata-uri) ERR-INVALID-INPUT)
    
    (var-set governance-token-name token-name)
    (var-set governance-token-symbol token-symbol)
    (var-set governance-token-decimals token-decimals)
    (var-set governance-token-metadata-uri metadata-uri)
    
    (try! (ft-mint? governance-token initial-token-supply contract-deployer))
    
    (map-set voting-power-delegates contract-deployer contract-deployer)
    (map-set delegated-vote-count contract-deployer initial-token-supply)
    
    (map-set voting-power-checkpoints 
      {account-address: contract-deployer, checkpoint-index: u0}
      {block-height: stacks-block-height, vote-weight: initial-token-supply})
    (map-set checkpoint-count contract-deployer u1)
    
    (print {event: "initialized", supply: initial-token-supply, owner: contract-deployer})
    (ok true)))

;; Pause all contract operations
(define-public (pause)
  (begin
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (var-set contract-is-paused true)
    (print {event: "paused"})
    (ok true)))

;; Resume contract operations
(define-public (unpause)
  (begin
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (var-set contract-is-paused false)
    (print {event: "unpaused"})
    (ok true)))

;; Transfer tokens to another account
(define-public (transfer (transfer-amount uint) (sender-address principal) (recipient-address principal) (transfer-memo (optional (buff 34))))
  (begin
    (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq sender-address tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq sender-address recipient-address)) ERR-INVALID-RECIPIENT)
    
    (let ((sender-delegate-address (default-to sender-address (map-get? voting-power-delegates sender-address)))
          (recipient-delegate-address (default-to recipient-address (map-get? voting-power-delegates recipient-address)))
          (current-block-height stacks-block-height))
      
      (try! (ft-transfer? governance-token transfer-amount sender-address recipient-address))
      
      (let ((sender-current-votes (default-to u0 (map-get? delegated-vote-count sender-delegate-address))))
        (let ((sender-new-votes (if (>= sender-current-votes transfer-amount) (- sender-current-votes transfer-amount) u0)))
          (map-set delegated-vote-count sender-delegate-address sender-new-votes)
          (let ((sender-checkpoint-index (default-to u0 (map-get? checkpoint-count sender-delegate-address))))
            (map-set voting-power-checkpoints 
              {account-address: sender-delegate-address, checkpoint-index: sender-checkpoint-index}
              {block-height: current-block-height, vote-weight: sender-new-votes})
            (map-set checkpoint-count sender-delegate-address (+ sender-checkpoint-index u1)))))
      
      (let ((recipient-current-votes (default-to u0 (map-get? delegated-vote-count recipient-delegate-address))))
        (let ((recipient-new-votes (+ recipient-current-votes transfer-amount)))
          (map-set delegated-vote-count recipient-delegate-address recipient-new-votes)
          (let ((recipient-checkpoint-index (default-to u0 (map-get? checkpoint-count recipient-delegate-address))))
            (map-set voting-power-checkpoints 
              {account-address: recipient-delegate-address, checkpoint-index: recipient-checkpoint-index}
              {block-height: current-block-height, vote-weight: recipient-new-votes})
            (map-set checkpoint-count recipient-delegate-address (+ recipient-checkpoint-index u1)))))
      
      (print {event: "transfer", from: sender-address, to: recipient-address, amount: transfer-amount})
      (ok true))))

;; Approve spending allowance for another account
(define-public (approve (approved-spender principal) (allowance-amount uint))
  (begin
    (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (not (is-eq approved-spender tx-sender)) ERR-INVALID-SPENDER)
    (asserts! (is-principal-valid approved-spender) ERR-INVALID-INPUT)
    (asserts! (is-amount-valid allowance-amount) ERR-INVALID-INPUT)
    (map-set transfer-allowances {token-owner: tx-sender, approved-spender: approved-spender} allowance-amount)
    (print {event: "approval", owner: tx-sender, spender: approved-spender, amount: allowance-amount})
    (ok true)))

;; Transfer tokens using approved allowance
(define-public (transfer-from (sender-address principal) (recipient-address principal) (transfer-amount uint) (transfer-memo (optional (buff 34))))
  (let ((current-allowance (default-to u0 (map-get? transfer-allowances {token-owner: sender-address, approved-spender: tx-sender}))))
    (begin
      (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
      (asserts! (>= current-allowance transfer-amount) ERR-INSUFFICIENT-ALLOWANCE)
      (asserts! (not (is-eq sender-address recipient-address)) ERR-INVALID-RECIPIENT)
      
      (map-set transfer-allowances {token-owner: sender-address, approved-spender: tx-sender} (- current-allowance transfer-amount))
      
      (let ((sender-delegate-address (default-to sender-address (map-get? voting-power-delegates sender-address)))
            (recipient-delegate-address (default-to recipient-address (map-get? voting-power-delegates recipient-address)))
            (current-block-height stacks-block-height))
        
        (try! (ft-transfer? governance-token transfer-amount sender-address recipient-address))
        
        (let ((sender-current-votes (default-to u0 (map-get? delegated-vote-count sender-delegate-address))))
          (let ((sender-new-votes (if (>= sender-current-votes transfer-amount) (- sender-current-votes transfer-amount) u0)))
            (map-set delegated-vote-count sender-delegate-address sender-new-votes)
            (let ((sender-checkpoint-index (default-to u0 (map-get? checkpoint-count sender-delegate-address))))
              (map-set voting-power-checkpoints 
                {account-address: sender-delegate-address, checkpoint-index: sender-checkpoint-index}
                {block-height: current-block-height, vote-weight: sender-new-votes})
              (map-set checkpoint-count sender-delegate-address (+ sender-checkpoint-index u1)))))
        
        (let ((recipient-current-votes (default-to u0 (map-get? delegated-vote-count recipient-delegate-address))))
          (let ((recipient-new-votes (+ recipient-current-votes transfer-amount)))
            (map-set delegated-vote-count recipient-delegate-address recipient-new-votes)
            (let ((recipient-checkpoint-index (default-to u0 (map-get? checkpoint-count recipient-delegate-address))))
              (map-set voting-power-checkpoints 
                {account-address: recipient-delegate-address, checkpoint-index: recipient-checkpoint-index}
                {block-height: current-block-height, vote-weight: recipient-new-votes})
              (map-set checkpoint-count recipient-delegate-address (+ recipient-checkpoint-index u1)))))
        
        (print {event: "transfer-from", from: sender-address, to: recipient-address, amount: transfer-amount, spender: tx-sender})
        (ok true)))))

;; Delegate voting power to another account
(define-public (delegate (delegatee-address principal))
  (let ((delegator-address tx-sender)
        (current-delegate-address (default-to delegator-address (map-get? voting-power-delegates delegator-address)))
        (delegator-token-balance (ft-get-balance governance-token delegator-address))
        (current-block-height stacks-block-height))
    (begin
      (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (not (is-eq delegator-address delegatee-address)) ERR-SELF-DELEGATION)
      (asserts! (is-principal-valid delegatee-address) ERR-INVALID-INPUT)
      
      (map-set voting-power-delegates delegator-address delegatee-address)
      
      (let ((current-delegate-votes (default-to u0 (map-get? delegated-vote-count current-delegate-address))))
        (let ((updated-current-delegate-votes (if (>= current-delegate-votes delegator-token-balance) (- current-delegate-votes delegator-token-balance) u0)))
          (map-set delegated-vote-count current-delegate-address updated-current-delegate-votes)
          (let ((current-delegate-checkpoint-index (default-to u0 (map-get? checkpoint-count current-delegate-address))))
            (map-set voting-power-checkpoints 
              {account-address: current-delegate-address, checkpoint-index: current-delegate-checkpoint-index}
              {block-height: current-block-height, vote-weight: updated-current-delegate-votes})
            (map-set checkpoint-count current-delegate-address (+ current-delegate-checkpoint-index u1)))))
      
      (let ((new-delegate-votes (default-to u0 (map-get? delegated-vote-count delegatee-address))))
        (let ((updated-delegatee-votes (+ new-delegate-votes delegator-token-balance)))
          (map-set delegated-vote-count delegatee-address updated-delegatee-votes)
          (let ((new-delegate-checkpoint-index (default-to u0 (map-get? checkpoint-count delegatee-address))))
            (map-set voting-power-checkpoints 
              {account-address: delegatee-address, checkpoint-index: new-delegate-checkpoint-index}
              {block-height: current-block-height, vote-weight: updated-delegatee-votes})
            (map-set checkpoint-count delegatee-address (+ new-delegate-checkpoint-index u1)))))
      
      (print {event: "delegate-changed", delegator: delegator-address, from: current-delegate-address, to: delegatee-address})
      (ok true))))

;; Mint new tokens to an account
(define-public (mint (recipient-address principal) (mint-amount uint))
  (begin
    (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> mint-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-principal-valid recipient-address) ERR-INVALID-INPUT)
    
    (try! (ft-mint? governance-token mint-amount recipient-address))
    
    (if (is-none (map-get? voting-power-delegates recipient-address))
        (map-set voting-power-delegates recipient-address recipient-address)
        true)
    
    (let ((recipient-delegate-address (default-to recipient-address (map-get? voting-power-delegates recipient-address)))
          (current-block-height stacks-block-height))
      (let ((current-delegate-votes (default-to u0 (map-get? delegated-vote-count recipient-delegate-address))))
        (let ((updated-delegate-votes (+ current-delegate-votes mint-amount)))
          (map-set delegated-vote-count recipient-delegate-address updated-delegate-votes)
          (let ((delegate-checkpoint-index (default-to u0 (map-get? checkpoint-count recipient-delegate-address))))
            (map-set voting-power-checkpoints 
              {account-address: recipient-delegate-address, checkpoint-index: delegate-checkpoint-index}
              {block-height: current-block-height, vote-weight: updated-delegate-votes})
            (map-set checkpoint-count recipient-delegate-address (+ delegate-checkpoint-index u1))))))
    
    (print {event: "mint", to: recipient-address, amount: mint-amount})
    (ok true)))

;; Burn tokens from sender's balance
(define-public (burn (burn-amount uint))
  (let ((sender-address tx-sender)
        (sender-delegate-address (default-to sender-address (map-get? voting-power-delegates sender-address)))
        (current-block-height stacks-block-height))
    (begin
      (asserts! (not (var-get contract-is-paused)) ERR-CONTRACT-PAUSED)
      (asserts! (> burn-amount u0) ERR-INVALID-AMOUNT)
      
      (try! (ft-burn? governance-token burn-amount sender-address))
      
      (let ((current-delegate-votes (default-to u0 (map-get? delegated-vote-count sender-delegate-address))))
        (let ((updated-delegate-votes (if (>= current-delegate-votes burn-amount) (- current-delegate-votes burn-amount) u0)))
          (map-set delegated-vote-count sender-delegate-address updated-delegate-votes)
          (let ((delegate-checkpoint-index (default-to u0 (map-get? checkpoint-count sender-delegate-address))))
            (map-set voting-power-checkpoints 
              {account-address: sender-delegate-address, checkpoint-index: delegate-checkpoint-index}
              {block-height: current-block-height, vote-weight: updated-delegate-votes})
            (map-set checkpoint-count sender-delegate-address (+ delegate-checkpoint-index u1)))))
      
      (print {event: "burn", from: sender-address, amount: burn-amount})
      (ok true))))

;; Update token metadata URI
(define-public (set-token-uri (new-metadata-uri (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-uri-valid new-metadata-uri) ERR-INVALID-INPUT)
    (var-set governance-token-metadata-uri new-metadata-uri)
    (print {event: "token-uri-updated", uri: new-metadata-uri})
    (ok true)))

;; Emergency token withdrawal when contract is paused
(define-public (emergency-withdraw (withdrawal-amount uint) (recipient-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-deployer) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get contract-is-paused) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-principal-valid recipient-address) ERR-INVALID-INPUT)
    (ft-transfer? governance-token withdrawal-amount tx-sender recipient-address)))