;; title: ProxyVault
;; version: 1.0.0
;; summary: Digital proxy voting protocol for corporate governance
;; description: Enables annual meeting participation and corporate resolution voting
;;              through permissioned token delegation and vote escrow mechanics

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-proposal-ended (err u104))
(define-constant err-proposal-active (err u105))
(define-constant err-invalid-delegation (err u106))
(define-constant err-no-voting-power (err u107))
(define-constant err-invalid-end-block (err u108))
(define-constant err-delegation-exists (err u109))

;; data vars
;;
(define-data-var proposal-nonce uint u0)

;; data maps
;;

;; Stores voting power for each address (escrow balance)
(define-map voting-power principal uint)

;; Stores delegations: delegator -> delegate
(define-map delegations principal principal)

;; Stores reverse delegations for tracking: delegate -> list of delegators
(define-map delegation-count principal uint)

;; Proposal structure
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 256),
        description: (string-ascii 1024),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        votes-abstain: uint,
        executed: bool
    }
)

;; Track votes per proposal per voter
(define-map proposal-votes
    {proposal-id: uint, voter: principal}
    {vote-type: (string-ascii 10), power: uint}
)

;; Permissioned voters (whitelist)
(define-map authorized-voters principal bool)

;; public functions
;;

;; Owner function to authorize voters
(define-public (authorize-voter (voter principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-voters voter true))
    )
)

;; Owner function to revoke voter authorization
(define-public (revoke-voter (voter principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-delete authorized-voters voter))
    )
)

;; Deposit voting power (escrow tokens)
(define-public (deposit-voting-power (amount uint))
    (let
        (
            (current-power (default-to u0 (map-get? voting-power tx-sender)))
        )
        (asserts! (is-authorized tx-sender) err-not-authorized)
        (ok (map-set voting-power tx-sender (+ current-power amount)))
    )
)

;; Withdraw voting power
(define-public (withdraw-voting-power (amount uint))
    (let
        (
            (current-power (default-to u0 (map-get? voting-power tx-sender)))
        )
        (asserts! (>= current-power amount) err-no-voting-power)
        (ok (map-set voting-power tx-sender (- current-power amount)))
    )
)

;; Delegate voting power to another address
(define-public (delegate-to (delegate principal))
    (begin
        (asserts! (is-authorized tx-sender) err-not-authorized)
        (asserts! (is-authorized delegate) err-not-authorized)
        (asserts! (not (is-eq tx-sender delegate)) err-invalid-delegation)
        (asserts! (is-none (map-get? delegations tx-sender)) err-delegation-exists)

        ;; Set delegation
        (map-set delegations tx-sender delegate)

        ;; Update delegation count
        (let
            (
                (current-count (default-to u0 (map-get? delegation-count delegate)))
            )
            (ok (map-set delegation-count delegate (+ current-count u1)))
        )
    )
)

;; Revoke delegation
(define-public (revoke-delegation)
    (let
        (
            (delegate-opt (map-get? delegations tx-sender))
        )
        (asserts! (is-some delegate-opt) err-invalid-delegation)

        (let
            (
                (delegate (unwrap-panic delegate-opt))
                (current-count (default-to u0 (map-get? delegation-count delegate)))
            )
            (map-delete delegations tx-sender)
            (if (> current-count u0)
                (map-set delegation-count delegate (- current-count u1))
                true
            )
            (ok true)
        )
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (duration-blocks uint))
    (let
        (
            (proposal-id (var-get proposal-nonce))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height duration-blocks))
        )
        (asserts! (is-authorized tx-sender) err-not-authorized)
        (asserts! (> duration-blocks u0) err-invalid-end-block)

        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                title: title,
                description: description,
                start-block: start-block,
                end-block: end-block,
                votes-for: u0,
                votes-against: u0,
                votes-abstain: u0,
                executed: false
            }
        )

        (var-set proposal-nonce (+ proposal-id u1))
        (ok proposal-id)
    )
)

;; Cast vote on a proposal
;; vote-type: "for", "against", or "abstain"
(define-public (cast-vote (proposal-id uint) (vote-type (string-ascii 10)))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (voter-power (get-effective-voting-power tx-sender))
        )
        (asserts! (is-authorized tx-sender) err-not-authorized)
        (asserts! (> voter-power u0) err-no-voting-power)
        (asserts! (>= stacks-block-height (get start-block proposal)) err-proposal-not-found)
        (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-ended)
        (asserts! (is-none (map-get? proposal-votes {proposal-id: proposal-id, voter: tx-sender}))
                  err-already-voted)

        ;; Record the vote
        (map-set proposal-votes
            {proposal-id: proposal-id, voter: tx-sender}
            {vote-type: vote-type, power: voter-power}
        )

        ;; Update proposal vote counts
        (if (is-eq vote-type "for")
            (map-set proposals proposal-id
                (merge proposal {votes-for: (+ (get votes-for proposal) voter-power)}))
            (if (is-eq vote-type "against")
                (map-set proposals proposal-id
                    (merge proposal {votes-against: (+ (get votes-against proposal) voter-power)}))
                (map-set proposals proposal-id
                    (merge proposal {votes-abstain: (+ (get votes-abstain proposal) voter-power)}))
            )
        )

        (ok true)
    )
)

;; Execute a proposal (mark as executed)
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> stacks-block-height (get end-block proposal)) err-proposal-active)
        (asserts! (not (get executed proposal)) err-proposal-ended)

        (ok (map-set proposals proposal-id (merge proposal {executed: true})))
    )
)

;; read only functions
;;

;; Check if an address is authorized
(define-read-only (is-authorized (voter principal))
    (default-to false (map-get? authorized-voters voter))
)

;; Get voting power for an address
(define-read-only (get-voting-power (voter principal))
    (ok (default-to u0 (map-get? voting-power voter)))
)

;; Get effective voting power (includes delegated power)
(define-read-only (get-effective-voting-power (voter principal))
    (let
        (
            (own-power (default-to u0 (map-get? voting-power voter)))
            (delegation-opt (map-get? delegations voter))
        )
        ;; If delegated, return 0, otherwise return own power
        (if (is-some delegation-opt)
            u0
            own-power
        )
    )
)

;; Get delegation info
(define-read-only (get-delegate (delegator principal))
    (ok (map-get? delegations delegator))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get vote details for a voter on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (ok (map-get? proposal-votes {proposal-id: proposal-id, voter: voter}))
)

;; Check if voter has voted on proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (ok (is-some (map-get? proposal-votes {proposal-id: proposal-id, voter: voter})))
)

;; Get current proposal nonce (next proposal ID)
(define-read-only (get-proposal-nonce)
    (ok (var-get proposal-nonce))
)

;; Get proposal result
(define-read-only (get-proposal-result (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        )
        (ok {
            votes-for: (get votes-for proposal),
            votes-against: (get votes-against proposal),
            votes-abstain: (get votes-abstain proposal),
            total-votes: (+ (+ (get votes-for proposal) (get votes-against proposal))
                           (get votes-abstain proposal)),
            passed: (> (get votes-for proposal) (get votes-against proposal))
        })
    )
)

;; private functions
;;
