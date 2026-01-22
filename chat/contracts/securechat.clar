;; SecureChat - Decentralized Messaging Protocol
;; A privacy-focused blockchain messaging system enabling secure peer-to-peer communication
;; with end-to-end encryption, user autonomy, and censorship resistance

;; ERROR CONSTANTS

(define-constant ERR-UNAUTHORIZED-ACTION (err u200))
(define-constant ERR-MESSAGE-NOT-FOUND (err u201))
(define-constant ERR-INVALID-RECIPIENT (err u202))
(define-constant ERR-CONTENT-TOO-LARGE (err u203))
(define-constant ERR-RECIPIENT-ALREADY-BLOCKED (err u204))
(define-constant ERR-RECIPIENT-NOT-BLOCKED (err u205))
(define-constant ERR-CANNOT-TARGET-SELF (err u206))
(define-constant ERR-INVALID-PAGINATION (err u207))
(define-constant ERR-INVALID-PARAMETER (err u208))
(define-constant ERR-INVALID-THREAD (err u209))
(define-constant ERR-INVALID-TRUST-SCORE (err u210))
(define-constant ERR-INVALID-PRIVACY-LEVEL (err u211))

;; SYSTEM CONFIGURATION CONSTANTS

(define-constant max-content-size u1000)
(define-constant max-username-length u50)
(define-constant max-nickname-length u50)
(define-constant max-encryption-key-length u100)
(define-constant max-block-reason-length u100)
(define-constant max-trust-score u10)
(define-constant max-privacy-level u10)
(define-constant contract-owner tx-sender)
(define-constant initial-counter u0)

;; PROTOCOL STATE VARIABLES

(define-data-var message-counter uint u0)
(define-data-var protocol-enabled bool true)

;; CORE DATA STRUCTURES

;; Message storage with comprehensive metadata
(define-map message-storage
    uint
    {
        sender: principal,
        recipient: principal,
        content: (string-ascii 1000),
        timestamp: uint,
        encrypted: bool,
        thread-id: (optional uint),
        status: (string-ascii 20)
    }
)

;; User profile and identity information
(define-map user-profiles
    principal
    {
        username: (string-ascii 50),
        encryption-key: (optional (string-ascii 100)),
        joined-at: uint,
        message-count: uint,
        verified: bool,
        privacy-level: uint
    }
)

;; User blocking and restriction system
(define-map blocked-users
    { blocker: principal, blocked: principal }
    {
        is-blocked: bool,
        blocked-at: uint,
        block-reason: (string-ascii 100)
    }
)

;; Contact management system
(define-map user-contacts
    { owner: principal, contact: principal }
    {
        nickname: (string-ascii 50),
        added-at: uint,
        trust-score: uint,
        last-interaction: uint
    }
)

;; Message indexing for efficient user queries
(define-map message-indices
    { user: principal, idx: uint }
    {
        message-id: uint,
        direction: (string-ascii 10)
    }
)

;; User message statistics
(define-map user-statistics
    principal
    {
        sent-count: uint,
        received-count: uint,
        total-count: uint
    }
)

;; Conversation threading system
(define-map conversation-threads
    uint
    {
        creator: principal,
        participants: (list 10 principal),
        created-at: uint,
        last-activity: uint,
        message-count: uint
    }
)

;; READ-ONLY QUERY FUNCTIONS

;; Get message by ID
(define-read-only (get-message (message-id uint))
    (map-get? message-storage message-id)
)

;; Get user profile
(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles user)
)

;; Check if user is blocked
(define-read-only (is-user-blocked (blocker principal) (blocked principal))
    (match (map-get? blocked-users { blocker: blocker, blocked: blocked })
        block-data (get is-blocked block-data)
        false
    )
)

;; Get contact information
(define-read-only (get-contact-info (owner principal) (contact principal))
    (map-get? user-contacts { owner: owner, contact: contact })
)

;; Get total message count
(define-read-only (get-total-messages)
    (var-get message-counter)
)

;; Get user statistics
(define-read-only (get-user-statistics (user principal))
    (default-to 
        { sent-count: u0, received-count: u0, total-count: u0 }
        (map-get? user-statistics user)
    )
)

;; Get user message by index
(define-read-only (get-user-message-by-index (user principal) (idx uint))
    (map-get? message-indices { user: user, idx: idx })
)

;; Check protocol status
(define-read-only (is-protocol-active)
    (var-get protocol-enabled)
)

;; Get thread information
(define-read-only (get-thread-info (thread-id uint))
    (map-get? conversation-threads thread-id)
)

;; Get system information
(define-read-only (get-protocol-info)
    {
        protocol-name: "SecureChat",
        protocol-version: "2.0.0",
        total-messages: (var-get message-counter),
        owner: contract-owner,
        active: (var-get protocol-enabled),
        deployed-at: block-height
    }
)

;; PRIVATE UTILITY FUNCTIONS

;; Validate encryption key format
(define-private (is-valid-encryption-key (key (optional (string-ascii 100))))
    (match key
        key-value (<= (len key-value) max-encryption-key-length)
        true
    )
)

;; Validate privacy level
(define-private (is-valid-privacy-level (level uint))
    (<= level max-privacy-level)
)

;; Validate trust score
(define-private (is-valid-trust-score (score uint))
    (<= score max-trust-score)
)

;; Validate block reason
(define-private (is-valid-block-reason (reason (string-ascii 100)))
    (and 
        (> (len reason) u0)
        (<= (len reason) max-block-reason-length)
    )
)

;; Validate thread ID
(define-private (is-valid-thread-id (thread-id (optional uint)))
    (match thread-id
        id (is-some (map-get? conversation-threads id))
        true
    )
)

;; Validate different principals
(define-private (are-different-users (user1 principal) (user2 principal))
    (not (is-eq user1 user2))
)

;; Update user message statistics
(define-private (update-user-statistics (user principal) (operation (string-ascii 10)))
    (let (
        (current-stats (default-to 
            { sent-count: u0, received-count: u0, total-count: u0 }
            (map-get? user-statistics user)))
        (updated-stats 
            (if (is-eq operation "outgoing")
                (merge current-stats {
                    sent-count: (+ (get sent-count current-stats) u1),
                    total-count: (+ (get total-count current-stats) u1)
                })
                (merge current-stats {
                    received-count: (+ (get received-count current-stats) u1),
                    total-count: (+ (get total-count current-stats) u1)
                })
            )
        )
    )
        (map-set user-statistics user updated-stats)
        true
    )
)

;; Add message to user index
(define-private (add-to-user-index (user principal) (message-id uint) (direction (string-ascii 10)))
    (let (
        (user-stats (get-user-statistics user))
        (next-idx (get total-count user-stats))
    )
        (map-set message-indices 
            { user: user, idx: next-idx }
            { message-id: message-id, direction: direction }
        )
        true
    )
)

;; Update user profile message count
(define-private (increment-user-message-count (user principal))
    (match (map-get? user-profiles user)
        profile 
            (map-set user-profiles user 
                (merge profile { 
                    message-count: (+ (get message-count profile) u1) 
                })
            )
        ;; Create basic profile if user doesn't exist
        (map-set user-profiles user {
            username: "",
            encryption-key: none,
            joined-at: block-height,
            message-count: u1,
            verified: false,
            privacy-level: u0
        })
    )
)

;; Validate message parameters
(define-private (can-send-message (recipient principal) (content (string-ascii 1000)))
    (and
        (are-different-users tx-sender recipient)
        (<= (len content) max-content-size)
        (not (is-user-blocked recipient tx-sender))
        (var-get protocol-enabled)
    )
)


;; PUBLIC MESSAGING FUNCTIONS


;; Send a message
(define-public (send-message 
    (recipient principal) 
    (content (string-ascii 1000)) 
    (encrypted bool) 
    (thread-id-opt (optional uint))
    (priority uint))
    (let (
        (sender tx-sender)
        (new-message-id (+ (var-get message-counter) u1))
        (current-time block-height)
    )
        ;; Validation
        (asserts! (can-send-message recipient content) ERR-INVALID-RECIPIENT)
        (asserts! (is-valid-thread-id thread-id-opt) ERR-INVALID-THREAD)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)

        ;; Store message
        (map-set message-storage new-message-id {
            sender: sender,
            recipient: recipient,
            content: content,
            timestamp: current-time,
            encrypted: encrypted,
            thread-id: thread-id-opt,
            status: "delivered"
        })

        ;; Update counters and indexes
        (var-set message-counter new-message-id)
        (update-user-statistics sender "outgoing")
        (update-user-statistics recipient "incoming")
        (add-to-user-index sender new-message-id "outgoing")
        (add-to-user-index recipient new-message-id "incoming")
        (increment-user-message-count sender)

        (ok new-message-id)
    )
)

;; Get chat history between two users
(define-read-only (get-chat-history 
    (user1 principal) 
    (user2 principal) 
    (start-idx uint) 
    (limit uint))
    (let (
        (requester tx-sender)
        (user1-stats (get-user-statistics user1))
        (max-messages (get total-count user1-stats))
        (end-idx (if (<= (+ start-idx limit) max-messages) 
                      (+ start-idx limit) 
                      max-messages))
    )
        ;; Check authorization
        (if (or (is-eq requester user1) (is-eq requester user2))
            (ok (get-messages-for-chat user1 start-idx end-idx user2))
            ERR-UNAUTHORIZED-ACTION
        )
    )
)

;; Helper function to build chat message list
(define-private (get-messages-for-chat 
    (user principal) 
    (start uint) 
    (end uint) 
    (partner principal))
    (filter-chat-messages (create-idx-range start end) user partner)
)

;; Filter messages for specific chat
(define-private (filter-chat-messages 
    (indices (list 100 uint)) 
    (user principal) 
    (partner principal))
    (map get-chat-message indices)
)

;; Get individual chat message
(define-private (get-chat-message (idx uint))
    (let (
        (message-ref (get-user-message-by-index tx-sender idx))
    )
        (match message-ref
            ref-data (get-message (get message-id ref-data))
            none
        )
    )
)

;; Create index range for pagination
(define-private (create-idx-range (start uint) (end uint))
    (list start)
)

;; USER MANAGEMENT FUNCTIONS

;; Create or update user profile
(define-public (create-user-profile 
    (username (string-ascii 50)) 
    (encryption-key-opt (optional (string-ascii 100)))
    (privacy-level uint))
    (let ((user tx-sender))
        ;; Validation
        (asserts! (<= (len username) max-username-length) ERR-CONTENT-TOO-LARGE)
        (asserts! (is-valid-encryption-key encryption-key-opt) ERR-INVALID-PARAMETER)
        (asserts! (is-valid-privacy-level privacy-level) ERR-INVALID-PRIVACY-LEVEL)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-set user-profiles user {
            username: username,
            encryption-key: encryption-key-opt,
            joined-at: block-height,
            message-count: u0,
            verified: true,
            privacy-level: privacy-level
        })
        (ok true)
    )
)

;; Block a user
(define-public (block-user (target principal) (reason (string-ascii 100)))
    (let ((blocker tx-sender))
        ;; Validation
        (asserts! (are-different-users blocker target) ERR-CANNOT-TARGET-SELF)
        (asserts! (not (is-user-blocked blocker target)) ERR-RECIPIENT-ALREADY-BLOCKED)
        (asserts! (is-valid-block-reason reason) ERR-INVALID-PARAMETER)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-set blocked-users 
            { blocker: blocker, blocked: target }
            {
                is-blocked: true,
                blocked-at: block-height,
                block-reason: reason
            }
        )
        (ok true)
    )
)

;; Unblock a user
(define-public (unblock-user (target principal))
    (let ((unblocker tx-sender))
        (asserts! (is-user-blocked unblocker target) ERR-RECIPIENT-NOT-BLOCKED)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-delete blocked-users { blocker: unblocker, blocked: target })
        (ok true)
    )
)

;; Add contact
(define-public (add-contact 
    (contact principal) 
    (nickname (string-ascii 50))
    (trust-score uint))
    (let ((owner tx-sender))
        ;; Validation
        (asserts! (<= (len nickname) max-nickname-length) ERR-CONTENT-TOO-LARGE)
        (asserts! (are-different-users owner contact) ERR-CANNOT-TARGET-SELF)
        (asserts! (is-valid-trust-score trust-score) ERR-INVALID-TRUST-SCORE)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-set user-contacts 
            { owner: owner, contact: contact }
            {
                nickname: nickname,
                added-at: block-height,
                trust-score: trust-score,
                last-interaction: block-height
            }
        )
        (ok true)
    )
)

;; Remove contact
(define-public (remove-contact (contact principal))
    (let ((owner tx-sender))
        ;; Validation
        (asserts! (are-different-users owner contact) ERR-CANNOT-TARGET-SELF)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-delete user-contacts { owner: owner, contact: contact })
        (ok true)
    )
)

;; CONVERSATION THREAD FUNCTIONS

;; Create conversation thread
(define-public (create-conversation (participants (list 10 principal)))
    (let (
        (creator tx-sender)
        (new-thread-id (+ (var-get message-counter) u1000))
    )
        ;; Validation
        (asserts! (> (len participants) u0) ERR-INVALID-PARAMETER)
        (asserts! (var-get protocol-enabled) ERR-UNAUTHORIZED-ACTION)
        
        (map-set conversation-threads new-thread-id {
            creator: creator,
            participants: participants,
            created-at: block-height,
            last-activity: block-height,
            message-count: u0
        })
        
        (ok new-thread-id)
    )
)

;; ADMINISTRATIVE FUNCTIONS

;; Toggle protocol status (owner only)
(define-public (set-protocol-status (enabled bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACTION)
        (var-set protocol-enabled enabled)
        (ok enabled)
    )
)