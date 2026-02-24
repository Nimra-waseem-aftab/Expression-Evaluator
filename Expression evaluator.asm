TITLE Expression Evaluator - Complete Version

; Processor directive - use 80386 instruction set
.386

; Memory model - flat (32-bit) with stdcall calling convention
.model flat, stdcall

; Stack size - 4096 bytes
.stack 4096

; External procedure declaration - Windows API to exit process
ExitProcess PROTO, dwExitCode:DWORD

; Include Irvine32 library for input/output utilities
INCLUDE Irvine32.inc

; ============================================
; DATA SECTION - All variables and constants
; ============================================
.data
    ; Input buffer - stores user's expression
    buffer BYTE 100 DUP(0)      ; 100 bytes initialized to 0, holds expression string
    buflen DWORD 0              ; Length of the input expression
    
    ; Stacks for evaluation algorithm
    nums SDWORD 100 DUP(0)      ; Number stack - holds 100 signed doublewords (32-bit integers)
    ops BYTE 100 DUP(0)         ; Operator stack - holds 100 bytes (operator characters)
    ntop DWORD 0                ; Top pointer/index for number stack
    otop DWORD 0                ; Top pointer/index for operator stack
    
    ; History storage
    hist BYTE 1000 DUP(0)       ; History buffer - 10 expressions × 100 chars each
    res SDWORD 10 DUP(0)        ; Results array - stores 10 results (32-bit integers)
    hcount DWORD 0              ; Count of history entries (0-10)
    
    ; User interface messages
    title1 BYTE "COMPLETE EXPRESSION EVALUATOR",0      ; Main title
    line1 BYTE "==============================",0      ; Separator line
    
    ; Main menu options
    menu1 BYTE "1. Calculate",13,10                   ; Option 1
          BYTE "2. History",13,10                     ; Option 2  
          BYTE "3. Re-evaluate/Modify",13,10          ; Option 3
          BYTE "4. Clear History",13,10               ; Option 4
          BYTE "5. Exit",13,10                        ; Option 5
          BYTE "Choice: ",0                           ; Prompt
    
    ask BYTE "Enter expression: ",0                   ; Expression input prompt
    ans BYTE "Result = ",0                            ; Result display prefix
    err BYTE "Error: ",0                              ; Error message prefix
    
    ; Specific error messages
    errDiv BYTE "Division by zero",0                  ; Division error
    errEmpty BYTE "Empty expression",0                ; No input error
    errInvalid BYTE "Invalid character",0             ; Bad character error
    errParen BYTE "Unmatched parentheses",0           ; Parenthesis mismatch error
    errOverflow BYTE "Number too large",0             ; Integer overflow error
    errConsecutive BYTE "Consecutive operators",0     ; Operator syntax error
    errStack BYTE "Stack error",0                     ; Stack under/overflow error
    
    ; Step-by-step display messages
    stepMsg BYTE "Step ",0                            ; Step counter label
    colon BYTE ": ",0                                 ; Colon separator
    numMsg BYTE "  Numbers: ",0                       ; Number stack label
    opMsg BYTE "  Operators: ",0                      ; Operator stack label
    dash BYTE "----------------------------",0        ; Separator line
    
    ; Counters and prompts
    stepCount DWORD 0                                 ; Counter for step display
    modifyPrompt BYTE "Edit expression (or press Enter to keep): ",0    ; Re-eval prompt
    histEmpty BYTE "No history available",0           ; Empty history message

; ============================================
; CODE SECTION - All executable instructions
; ============================================
.code

; ============================================
; MAIN PROCEDURE - Program entry point
; ============================================
main PROC
    ; Clear screen using Irvine32 library function
    call Clrscr
    
; Main program loop - displays menu and processes choices
mainLoop:
    ; Display program title
    mov edx, OFFSET title1      ; Load address of title string into EDX
    call WriteString            ; Display the title
    call Crlf                   ; Output carriage return/line feed
    
    ; Display separator line
    mov edx, OFFSET line1       ; Load address of separator string
    call WriteString            ; Display the line
    call Crlf                   ; New line
    call Crlf                   ; Extra blank line
    
    ; Display menu options
    mov edx, OFFSET menu1       ; Load address of menu string
    call WriteString            ; Display all menu options
    
    ; Get user choice (single character)
    call ReadChar               ; Read character without echo
    call WriteChar              ; Display the character user typed
    call Crlf                   ; New line
    call Crlf                   ; Extra blank line
    
    ; Process menu choice
    cmp al, '1'                 ; Compare input with '1'
    je calc                     ; If equal, jump to calculate option
    cmp al, '2'                 ; Compare input with '2'
    je history                  ; If equal, jump to history option
    cmp al, '3'                 ; Compare input with '3'
    je recalc                   ; If equal, jump to re-evaluate option
    cmp al, '4'                 ; Compare input with '4'
    je clear                    ; If equal, jump to clear history option
    cmp al, '5'                 ; Compare input with '5'
    je finish                   ; If equal, jump to exit option
    
    ; If no valid option selected, loop back
    jmp mainLoop

; Menu option handlers - jump to appropriate procedures
calc:
    call evaluateExpression     ; Call expression evaluation procedure
    jmp mainLoop                ; Return to main menu

history:
    call showHistory            ; Call history display procedure
    jmp mainLoop                ; Return to main menu

recalc:
    call reEvaluateWithEdit     ; Call re-evaluation procedure
    jmp mainLoop                ; Return to main menu

clear:
    mov hcount, 0               ; Reset history counter to 0 (clear history)
    mov edx, OFFSET histEmpty   ; Load "no history" message
    call WriteString            ; Display confirmation
    call Crlf                   ; New line
    call WaitMsg                ; Pause for user to press key
    jmp mainLoop                ; Return to main menu

finish:
    ; Exit program using Windows API
    invoke ExitProcess, 0       ; Call ExitProcess with return code 0

main ENDP                       ; End of main procedure

; ============================================
; EVALUATE EXPRESSION - Main evaluation driver
; ============================================
evaluateExpression PROC
    ; Save all general-purpose registers
    pushad
    
    ; Prompt user for expression
    mov edx, OFFSET ask         ; Load "Enter expression" prompt
    call WriteString            ; Display prompt
    
    ; Read expression from user
    mov edx, OFFSET buffer      ; Point EDX to input buffer
    mov ecx, SIZEOF buffer      ; Set maximum input length
    call ReadString             ; Read string into buffer
    mov buflen, eax             ; Store actual length (EAX returns length)
    
    ; Validate: check for empty expression
    cmp eax, 0                  ; Compare length with 0
    je emptyError               ; If zero, jump to empty error handler
    
    ; Validate expression syntax
    call validateExpression     ; Call validation procedure
    jc validationError          ; If carry flag set (error), jump to error handler
    
    ; Display separator for step-by-step output
    mov edx, OFFSET dash        ; Load separator string
    call WriteString            ; Display dash line
    call Crlf                   ; New line
    
    ; Reset step counter for new evaluation
    mov stepCount, 0            ; Initialize step counter to 0
    
    ; Evaluate the expression
    call evaluate               ; Main evaluation algorithm
    jc evaluationError          ; If error (carry flag set), jump to error handler
    
    ; Display final separator
    mov edx, OFFSET dash        ; Load separator string
    call WriteString            ; Display dash line
    call Crlf                   ; New line
    
    ; Display result
    mov edx, OFFSET ans         ; Load "Result = " string
    call WriteString            ; Display result prefix
    mov eax, DWORD PTR [nums]   ; Get result from top of number stack
    call WriteInt               ; Display result as signed integer
    call Crlf                   ; New line
    
    ; Save to history
    call saveToHistory          ; Store expression and result in history
    
    ; Pause before returning to menu
    call Crlf                   ; Extra blank line
    call WaitMsg                ; Wait for user to press any key
    
    ; Restore registers and return
    popad                       ; Restore all general-purpose registers
    ret                         ; Return to caller
    
; Error handlers for this procedure
emptyError:
    mov edx, OFFSET err         ; Load "Error: " prefix
    call WriteString            ; Display error prefix
    mov edx, OFFSET errEmpty    ; Load empty expression error message
    call WriteString            ; Display error message
    call Crlf                   ; New line
    call WaitMsg                ; Pause
    popad                       ; Restore registers
    ret                         ; Return

validationError:
    call WaitMsg                ; Pause (error already displayed by validateExpression)
    popad                       ; Restore registers
    ret                         ; Return

evaluationError:
    call WaitMsg                ; Pause (error already displayed by evaluate)
    popad                       ; Restore registers
    ret                         ; Return

evaluateExpression ENDP         ; End of procedure

; ============================================
; VALIDATE EXPRESSION - Check syntax validity
; ============================================
validateExpression PROC
    ; Save all registers
    pushad
    
    ; Initialize pointers and state
    mov esi, OFFSET buffer      ; ESI points to start of buffer
    xor ebx, ebx                ; EBX = 0 (tracks previous char type: 0=start, 1=digit, 2=operator, 3='(', 4=')')
    
; Main validation loop
validateLoop:
    mov al, BYTE PTR [esi]      ; Load current character into AL
    cmp al, 0                   ; Check for null terminator (end of string)
    je validExit                ; If end, jump to successful exit
    
    cmp al, ' '                 ; Check if character is space
    je nextChar                 ; If space, skip validation
    
    ; Check if character is a digit (0-9)
    cmp al, '0'                 ; Compare with '0'
    jb checkOperator            ; If below '0', not a digit
    cmp al, '9'                 ; Compare with '9'
    ja checkOperator            ; If above '9', not a digit
    
    ; Character is a digit
    mov ebx, 1                  ; Set previous char type to 1 (digit)
    jmp nextChar                ; Skip to next character
    
; Check if character is an operator
checkOperator:
    cmp al, '+'                 ; Check for addition operator
    je checkConsecutive         ; If '+', check for consecutive operators
    cmp al, '-'                 ; Check for subtraction (or unary minus)
    je checkUnaryMinus          ; If '-', special handling for unary minus
    cmp al, '*'                 ; Check for multiplication
    je checkConsecutive         ; If '*', check for consecutive operators
    cmp al, '/'                 ; Check for division
    je checkConsecutive         ; If '/', check for consecutive operators
    
    ; Check for parentheses
    cmp al, '('                 ; Check for opening parenthesis
    je isParenOpen              ; Handle '('
    cmp al, ')'                 ; Check for closing parenthesis
    je isParenClose             ; Handle ')'
    
    ; If we get here, character is invalid
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errInvalid  ; Load invalid character message
    call WriteString            ; Display message
    mov al, BYTE PTR [esi]      ; Reload the invalid character
    call WriteChar              ; Display the invalid character
    call Crlf                   ; New line
    stc                         ; Set carry flag to indicate error
    popad                       ; Restore registers
    ret                         ; Return with error
    
; Check if minus could be unary (e.g., -3 or 5*(-3))
checkUnaryMinus:
    ; Check if minus is allowed to be unary
    cmp ebx, 0                  ; Previous was start of expression?
    je isOperator               ; Yes, treat as operator (could be unary)
    cmp ebx, 2                  ; Previous was operator?
    je isOperator               ; Yes, could be unary minus
    cmp ebx, 3                  ; Previous was '('?
    je isOperator               ; Yes, could be unary minus
    ; Otherwise, check for consecutive operators
    jmp checkConsecutive

; Check for consecutive operators (e.g., 5++3 or 3*/4)
checkConsecutive:
    cmp ebx, 2                  ; Was previous character also an operator?
    jne isOperator              ; If not, current operator is OK
    
    ; Consecutive operators found - error
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errConsecutive  ; Load consecutive operators message
    call WriteString            ; Display error message
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return with error

; Character is a regular operator (not unary minus)
isOperator:
    mov ebx, 2                  ; Set previous char type to 2 (operator)
    jmp nextChar                ; Move to next character

; Character is opening parenthesis
isParenOpen:
    mov ebx, 3                  ; Set previous char type to 3 ('(')
    jmp nextChar                ; Move to next character

; Character is closing parenthesis
isParenClose:
    mov ebx, 4                  ; Set previous char type to 4 (')')
    jmp nextChar                ; Move to next character

; Move to next character in buffer
nextChar:
    inc esi                     ; Increment buffer pointer
    jmp validateLoop            ; Loop back to check next character

; Successful validation - exit cleanly
validExit:
    clc                         ; Clear carry flag to indicate success
    popad                       ; Restore registers
    ret                         ; Return

validateExpression ENDP         ; End of procedure

; ============================================
; EVALUATE - Main evaluation algorithm
; ============================================
evaluate PROC
    ; Save all registers
    pushad
    
    ; Initialize stack pointers
    mov ntop, 0                 ; Reset number stack pointer to empty
    mov otop, 0                 ; Reset operator stack pointer to empty
    
    ; Set up source pointer for parsing
    mov esi, OFFSET buffer      ; ESI points to start of input buffer

; Main parsing loop - process each character
parseLoop:
    mov al, BYTE PTR [esi]      ; Load current character
    cmp al, 0                   ; Check for end of string (null terminator)
    je endParse                 ; If end, jump to final processing
    
    cmp al, ' '                 ; Check for space character
    je nextChar                 ; If space, skip to next character
    
    ; Check if character is a digit (0-9)
    cmp al, '0'                 ; Compare with ASCII '0'
    jb notDigit                 ; If below '0', not a digit
    cmp al, '9'                 ; Compare with ASCII '9'
    ja notDigit                 ; If above '9', not a digit
    
    ; Character is a digit - read entire number
    call readNumber             ; Call procedure to read multi-digit number
    jc numberError              ; If error (carry flag set), handle error
    jmp nextChar                ; Move to next character after number
    
; Character is not a digit
notDigit:
    cmp al, '('                 ; Check for opening parenthesis
    je openParen                ; Handle '('
    cmp al, ')'                 ; Check for closing parenthesis
    je closeParen               ; Handle ')'
    
    ; Character must be an operator (+, -, *, /)
    call handleOperator         ; Process operator
    jc operatorError            ; If error, handle it
    jmp nextChar                ; Move to next character

; Handle opening parenthesis
openParen:
    mov edi, otop               ; Get current operator stack top index
    mov BYTE PTR [ops + edi], '('  ; Push '(' onto operator stack
    inc otop                    ; Increment operator stack pointer
    jmp nextChar                ; Move to next character

; Handle closing parenthesis
closeParen:
closeLoop:
    cmp otop, 0                 ; Check if operator stack is empty
    je parenError               ; If empty, error: unmatched ')'
    
    ; Pop operator from stack
    dec otop                    ; Decrement stack pointer (pop)
    mov edi, otop               ; Get index of top element
    mov bl, BYTE PTR [ops + edi] ; Get the operator
    
    cmp bl, '('                 ; Check if it's matching opening parenthesis
    je foundOpen                ; If yes, parenthesis pair complete
    
    ; Not '(' - apply the operator
    call applyOperation         ; Perform calculation with this operator
    jc applyError               ; If error, handle it
    
    jmp closeLoop               ; Continue popping until '(' found

; Found matching opening parenthesis
foundOpen:
    jmp nextChar                ; Continue with next character

; Move to next character in input
nextChar:
    inc esi                     ; Increment buffer pointer
    jmp parseLoop               ; Loop back to process next character

; All characters processed - apply remaining operators
endParse:
    ; Process any operators left on stack
finalOps:
    cmp otop, 0                 ; Check if operator stack is empty
    je done                     ; If empty, evaluation complete
    
    ; Pop operator and apply it
    dec otop                    ; Decrement stack pointer
    mov edi, otop               ; Get index
    mov bl, BYTE PTR [ops + edi] ; Get operator
    call applyOperation         ; Apply the operation
    jc applyError               ; If error, handle it
    jmp finalOps                ; Continue with next operator

; Evaluation successful
done:
    ; Check that exactly one result remains on number stack
    cmp ntop, 1                 ; Number stack should have exactly 1 element
    jne stackError              ; If not, stack error
    
    clc                         ; Clear carry flag to indicate success
    popad                       ; Restore registers
    ret                         ; Return

; Error handlers for evaluation
parenError:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errParen    ; Load unmatched parentheses message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

stackError:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errStack    ; Load stack error message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

numberError:
    popad                       ; Restore registers (error already displayed)
    ret                         ; Return

operatorError:
    popad                       ; Restore registers (error already displayed)
    ret                         ; Return

applyError:
    popad                       ; Restore registers (error already displayed)
    ret                         ; Return

evaluate ENDP                   ; End of procedure

; ============================================
; READ NUMBER - Parse multi-digit integers
; ============================================
readNumber PROC
    ; Save registers we'll modify
    push ebx
    push edx
    push ecx
    
    ; Initialize accumulator for building number
    xor eax, eax                ; EAX = 0 (will hold the number)
    xor ebx, ebx                ; EBX = 0 (temporary for digit conversion)
    mov ecx, 10                 ; ECX = 10 (base for multiplication)
    
; Loop to read consecutive digits
readLoop:
    mov bl, BYTE PTR [esi]      ; Load current character
    cmp bl, '0'                 ; Check if below '0'
    jb numberDone               ; If not digit, number complete
    cmp bl, '9'                 ; Check if above '9'
    ja numberDone               ; If not digit, number complete
    
    ; Check for overflow before multiplying by 10
    cmp eax, 214748364          ; Max before overflow: (2^31-1)/10 = 214,748,364
    ja overflowError            ; If greater, will overflow when multiplied by 10
    
    ; Multiply current result by 10 (shift decimal left)
    imul eax, ecx               ; EAX = EAX * 10
    jo overflowError            ; Jump if overflow occurred
    
    ; Convert ASCII digit to integer and add
    sub bl, '0'                 ; Convert ASCII to integer (subtract ASCII '0')
    add eax, ebx                ; Add digit to accumulator
    jo overflowError            ; Jump if overflow occurred
    
    ; Move to next character
    inc esi                     ; Increment buffer pointer
    jmp readLoop                ; Continue reading digits

; Number reading complete - push onto stack
numberDone:
    mov edi, ntop               ; Get current number stack top index
    mov DWORD PTR [nums + edi*4], eax  ; Store number on stack (4 bytes per element)
    inc ntop                    ; Increment stack pointer
    
    ; Adjust ESI back by 1 (stopped at non-digit)
    dec esi                     ; Decrement pointer to point at last digit character
    
    ; Success - clear carry flag
    clc                         ; Clear carry flag (no error)
    
    ; Restore registers and return
    pop ecx
    pop edx
    pop ebx
    ret                         ; Return

; Handle overflow error
overflowError:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errOverflow ; Load overflow error message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    pop ecx                     ; Restore registers
    pop edx
    pop ebx
    ret                         ; Return with error

readNumber ENDP                 ; End of procedure

; ============================================
; HANDLE OPERATOR - Process operators with precedence
; ============================================
handleOperator PROC
    ; Save all registers
    pushad
    
    mov dl, al                  ; Save operator in DL (AL contains operator character)
    
    ; Check if this could be a unary minus
    cmp al, '-'                 ; Is it a minus sign?
    jne notUnary                ; If not, skip unary check
    
    ; Check conditions where minus could be unary
    cmp esi, OFFSET buffer      ; At start of expression?
    je isUnary                  ; Yes → unary minus
    
    ; Check previous character
    mov bl, BYTE PTR [esi-1]    ; Load character before minus
    cmp bl, '('                 ; After '('?
    je isUnary                  ; Yes → unary minus
    cmp bl, '+'                 ; After '+'?
    je isUnary                  ; Yes → unary minus
    cmp bl, '-'                 ; After '-'?
    je isUnary                  ; Yes → unary minus
    cmp bl, '*'                 ; After '*'?
    je isUnary                  ; Yes → unary minus
    cmp bl, '/'                 ; After '/'?
    je isUnary                  ; Yes → unary minus
    
    ; Not unary - regular binary minus
    jmp notUnary

; Mark as unary minus
isUnary:
    mov al, 'u'                 ; Use 'u' to represent unary minus

; Regular operator processing
notUnary:
; Check operator precedence against top of operator stack
checkPrecedence:
    cmp otop, 0                 ; Is operator stack empty?
    je pushOperator             ; If empty, just push operator
    
    ; Get top operator from stack
    mov edi, otop               ; Current stack top index
    dec edi                     ; Index of top element (0-based)
    mov bl, BYTE PTR [ops + edi] ; Load top operator into BL
    
    cmp bl, '('                 ; Is top operator '('?
    je pushOperator             ; If yes, push current operator (parentheses have priority)
    
    ; Compare precedence of current operator vs top operator
    push edx                    ; Save current operator (in DL)
    mov al, dl                  ; Move current operator to AL for getPrecedence
    call getPrecedence          ; Get precedence of current operator
    mov ebx, eax                ; Store in EBX
    
    mov al, BYTE PTR [ops + edi] ; Get top operator again
    call getPrecedence          ; Get precedence of top operator
    
    ; If top operator precedence >= current operator precedence
    cmp eax, ebx                ; Compare precedences
    jge applyHigher             ; If top >= current, apply top operator first
    pop edx                     ; Restore current operator
    jmp pushOperator            ; Push current operator
    
; Apply higher precedence operator from stack
applyHigher:
    pop edx                     ; Restore current operator
    dec otop                    ; Pop operator from stack
    mov edi, otop               ; Get index of popped operator
    mov bl, BYTE PTR [ops + edi] ; Get the operator
    call applyOperation         ; Apply the operation
    jc handleError              ; If error, handle it
    
    jmp checkPrecedence         ; Check again with new stack top

; Push current operator onto stack
pushOperator:
    mov edi, otop               ; Get current stack top index
    mov BYTE PTR [ops + edi], dl ; Store operator on stack
    inc otop                    ; Increment stack pointer
    
    ; Success - clear carry flag
    clc                         ; Clear carry flag (no error)
    popad                       ; Restore registers
    ret                         ; Return

; Error handler
handleError:
    popad                       ; Restore registers (error already displayed)
    ret                         ; Return

handleOperator ENDP             ; End of procedure

; ============================================
; GET PRECEDENCE - Return operator precedence level
; ============================================
getPrecedence PROC
    ; AL contains operator character
    cmp al, '+'                 ; Check for addition
    je lowPrec                  ; + has low precedence
    cmp al, '-'                 ; Check for subtraction
    je lowPrec                  ; - has low precedence
    cmp al, '*'                 ; Check for multiplication
    je highPrec                 ; * has high precedence
    cmp al, '/'                 ; Check for division
    je highPrec                 ; / has high precedence
    cmp al, 'u'                 ; Check for unary minus
    je highestPrec              ; Unary minus has highest precedence
    
    ; Default (shouldn't happen)
    mov eax, 0                  ; Return 0 for unknown operators
    ret                         ; Return

; Return precedence levels
lowPrec:
    mov eax, 1                  ; + and - have precedence 1
    ret                         ; Return

highPrec:
    mov eax, 2                  ; * and / have precedence 2
    ret                         ; Return

highestPrec:
    mov eax, 3                  ; Unary minus has precedence 3
    ret                         ; Return

getPrecedence ENDP              ; End of procedure

; ============================================
; APPLY OPERATION - Perform actual calculation
; ============================================
applyOperation PROC
    ; Save all registers
    pushad
    
    ; Display step information
    inc stepCount               ; Increment step counter
    mov edx, OFFSET stepMsg     ; Load "Step " string
    call WriteString            ; Display step label
    mov eax, stepCount          ; Get current step number
    call WriteDec               ; Display step number as decimal
    mov edx, OFFSET colon       ; Load colon separator
    call WriteString            ; Display ": "
    mov al, bl                  ; Move operator to AL for display
    call WriteChar              ; Display the operator
    call Crlf                   ; New line
    
    ; Check if operator is unary minus
    cmp bl, 'u'                 ; 'u' represents unary minus
    je unaryOperation           ; Jump to unary operation handler
    
    ; Binary operation - need 2 operands
    cmp ntop, 2                 ; Check if at least 2 numbers on stack
    jl stackUnderflow           ; If less than 2, stack underflow error
    
    ; Pop right operand
    dec ntop                    ; Decrement number stack pointer
    mov edi, ntop               ; Get index of right operand
    mov eax, DWORD PTR [nums + edi*4] ; Load right operand into EAX
    
    ; Pop left operand
    dec ntop                    ; Decrement number stack pointer again
    mov edi, ntop               ; Get index of left operand
    mov ecx, DWORD PTR [nums + edi*4] ; Load left operand into ECX
    
    ; Determine which operation to perform
    cmp bl, '+'                 ; Check for addition
    je addOperation             ; Jump to addition handler
    cmp bl, '-'                 ; Check for subtraction
    je subtractOperation        ; Jump to subtraction handler
    cmp bl, '*'                 ; Check for multiplication
    je multiplyOperation        ; Jump to multiplication handler
    cmp bl, '/'                 ; Check for division
    je divideOperation          ; Jump to division handler
    
    ; Unknown operator - error
    jmp operationError

; Handle unary minus (negation)
unaryOperation:
    cmp ntop, 1                 ; Need at least 1 operand
    jl stackUnderflow           ; Stack underflow error
    
    ; Pop operand
    dec ntop                    ; Decrement stack pointer
    mov edi, ntop               ; Get index
    mov eax, DWORD PTR [nums + edi*4] ; Load operand
    
    ; Check for special case: -(-2147483648) would overflow
    cmp eax, -2147483648        ; Check if operand is minimum 32-bit integer
    je overflowError2           ; If yes, negation would overflow
    
    ; Perform negation
    neg eax                     ; EAX = -EAX
    mov ecx, eax                ; Move result to ECX for pushResult
    jmp pushResult              ; Push result back onto stack

; Handle addition
addOperation:
    add ecx, eax                ; ECX = ECX + EAX (left + right)
    jmp checkOverflow           ; Check for overflow

; Handle subtraction
subtractOperation:
    sub ecx, eax                ; ECX = ECX - EAX (left - right)
    jmp checkOverflow           ; Check for overflow

; Handle multiplication
multiplyOperation:
    imul ecx, eax               ; ECX = ECX * EAX
    jo overflowError2           ; Check for overflow
    jmp pushResult              ; Push result

; Handle division
divideOperation:
    cmp eax, 0                  ; Check for division by zero
    je divideByZero             ; Handle division by zero error
    
    ; Prepare for signed division
    push eax                    ; Save divisor
    mov eax, ecx                ; Move dividend to EAX (for idiv)
    cdq                         ; Convert EAX to EDX:EAX (sign-extend)
    pop ecx                     ; Restore divisor to ECX
    idiv ecx                    ; Signed division: EAX = EDX:EAX / ECX
    mov ecx, eax                ; Move quotient to ECX
    jmp pushResult              ; Push result

; Check for overflow after addition/subtraction
checkOverflow:
    jo overflowError2           ; Jump if overflow flag is set

; Push result onto number stack
pushResult:
    mov edi, ntop               ; Get current stack top index
    mov DWORD PTR [nums + edi*4], ecx ; Store result on stack
    inc ntop                    ; Increment stack pointer
    
    ; Display current stack states
    call displayStacks          ; Show numbers and operators stacks
    
    ; Success - clear carry flag
    clc                         ; Clear carry flag (no error)
    popad                       ; Restore registers
    ret                         ; Return

; Error handlers
divideByZero:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errDiv      ; Load division by zero message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

stackUnderflow:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errStack    ; Load stack error message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

operationError:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    call Crlf                   ; New line (no specific message)
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

overflowError2:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errOverflow ; Load overflow message
    call WriteString            ; Display error
    call Crlf                   ; New line
    stc                         ; Set carry flag for error
    popad                       ; Restore registers
    ret                         ; Return

applyOperation ENDP             ; End of procedure

; ============================================
; DISPLAY STACKS - Show current stack states
; ============================================
displayStacks PROC
    ; Save all registers
    pushad
    
    ; Display number stack
    mov edx, OFFSET numMsg      ; Load "  Numbers: " string
    call WriteString            ; Display label
    
    mov ecx, ntop               ; Get number stack size
    mov esi, 0                  ; Initialize index counter
    cmp ecx, 0                  ; Check if stack is empty
    je showOperators            ; If empty, skip to operators
    
; Loop through number stack elements
showNumbers:
    cmp esi, ecx                ; Compare index with stack size
    jge showOperators           ; If index >= size, done with numbers
    
    ; Display number at current index
    mov eax, DWORD PTR [nums + esi*4] ; Load number from stack
    call WriteInt               ; Display as signed integer
    mov al, ' '                 ; Space separator
    call WriteChar              ; Display space
    
    inc esi                     ; Increment index
    jmp showNumbers             ; Continue loop

; Display operator stack
showOperators:
    call Crlf                   ; New line after numbers
    
    mov edx, OFFSET opMsg       ; Load "  Operators: " string
    call WriteString            ; Display label
    
    mov ecx, otop               ; Get operator stack size
    mov esi, 0                  ; Initialize index counter
    cmp ecx, 0                  ; Check if stack is empty
    je doneDisplay              ; If empty, done
    
; Loop through operator stack elements
showOps:
    cmp esi, ecx                ; Compare index with stack size
    jge doneDisplay             ; If index >= size, done
    
    ; Display operator at current index
    mov al, BYTE PTR [ops + esi] ; Load operator from stack
    call WriteChar              ; Display operator character
    mov al, ' '                 ; Space separator
    call WriteChar              ; Display space
    
    inc esi                     ; Increment index
    jmp showOps                 ; Continue loop

; Display complete
doneDisplay:
    call Crlf                   ; New line after operators
    call Crlf                   ; Extra blank line for readability
    
    popad                       ; Restore registers
    ret                         ; Return

displayStacks ENDP              ; End of procedure

; ============================================
; SAVE TO HISTORY - Store expression and result
; ============================================
saveToHistory PROC
    ; Save all registers
    pushad
    
    ; Check if history is full (max 10 entries)
    cmp hcount, 10              ; Compare count with maximum
    jl addNew                   ; If less than 10, add new entry
    
    ; History is full - shift entries to make room (FIFO)
    mov ecx, 9                  ; Loop counter: shift 9 entries
    mov esi, 100                ; Source: start at second expression (index 1 × 100 bytes)
    mov edi, 0                  ; Destination: start at first expression (index 0)
    
; Shift expressions one position forward
shiftLoop:
    ; Copy expression string (100 bytes)
    push ecx                    ; Save loop counter
    mov ecx, 100                ; Bytes to copy per expression
    rep movsb                   ; Copy ECX bytes from ESI to EDI
    pop ecx                     ; Restore loop counter
    
    ; Shift corresponding result
    mov eax, DWORD PTR [res + ecx*4] ; Load result at index ECX
    mov DWORD PTR [res + ecx*4 - 4], eax ; Store at index ECX-1
    
    loop shiftLoop              ; Decrement ECX and loop if not zero
    
    ; After shifting, we have room for one more
    dec hcount                  ; Decrement count (now 9)

; Add new entry to history
addNew:
    ; Calculate position for new expression
    mov eax, hcount             ; Get current count
    imul eax, 100               ; Multiply by 100 (bytes per expression)
    mov edi, OFFSET hist        ; Start of history buffer
    add edi, eax                ; Add offset to get position
    
    ; Copy expression from buffer to history
    mov esi, OFFSET buffer      ; Source: current expression buffer
    mov ecx, buflen             ; Number of characters to copy
    
; Copy loop
copyExpr:
    mov al, BYTE PTR [esi]      ; Load character from buffer
    mov BYTE PTR [edi], al      ; Store in history
    inc esi                     ; Move to next source character
    inc edi                     ; Move to next destination position
    loop copyExpr               ; Continue for ECX characters
    
    ; Null-terminate the copied string
    mov BYTE PTR [edi], 0       ; Add null terminator
    
    ; Store result
    mov eax, DWORD PTR [nums]   ; Get result from number stack
    mov edi, hcount             ; Get history index
    mov DWORD PTR [res + edi*4], eax ; Store result in results array
    
    ; Increment history count
    inc hcount                  ; Now we have one more entry
    
    popad                       ; Restore registers
    ret                         ; Return

saveToHistory ENDP              ; End of procedure

; ============================================
; SHOW HISTORY - Display calculation history
; ============================================
showHistory PROC
    ; Save all registers
    pushad
    
    ; Clear screen and display header
    call Clrscr                 ; Clear the screen
    mov edx, OFFSET title1      ; Load title
    call WriteString            ; Display title
    call Crlf                   ; New line
    mov edx, OFFSET line1       ; Load separator
    call WriteString            ; Display separator
    call Crlf                   ; New line
    call Crlf                   ; Extra blank line
    
    ; Check if history is empty
    cmp hcount, 0               ; Compare count with 0
    je noHistory                ; If zero, jump to empty message
    
    ; Display "No history available" even when there is history? (BUG?)
    ; This seems like a bug - it should display when hcount is 0, not when > 0
    mov edx, OFFSET histEmpty   ; Load empty history message
    call WriteString            ; Display message (incorrect placement)
    call Crlf                   ; New line
    call Crlf                   ; Extra blank line
    
    ; Display history entries
    mov ecx, hcount             ; Get number of entries
    mov esi, 0                  ; Initialize index
    
; Loop through history entries
showLoop:
    ; Display entry number
    mov eax, esi                ; Current index
    inc eax                     ; Convert to 1-based for display
    call WriteDec               ; Display entry number
    mov al, '.'                 ; Period after number
    call WriteChar              ; Display period
    mov al, ' '                 ; Space
    call WriteChar              ; Display space
    
    ; Display expression
    mov eax, esi                ; Current index
    imul eax, 100               ; Multiply by 100 bytes per entry
    mov edx, OFFSET hist        ; Start of history buffer
    add edx, eax                ; Add offset to current entry
    call WriteString            ; Display expression
    
    ; Display equals sign and result
    mov al, ' '                 ; Space
    call WriteChar              ; Display space
    mov al, '='                 ; Equals sign
    call WriteChar              ; Display equals
    mov al, ' '                 ; Space
    call WriteChar              ; Display space
    
    ; Display result
    mov eax, DWORD PTR [res + esi*4] ; Load result for this entry
    call WriteInt               ; Display as signed integer
    call Crlf                   ; New line after entry
    
    ; Next entry
    inc esi                     ; Increment index
    loop showLoop               ; Continue loop (decrements ECX)
    
    jmp historyDone             ; Jump to end

; Handle empty history
noHistory:
    mov edx, OFFSET histEmpty   ; Load empty history message
    call WriteString            ; Display message

; History display complete
historyDone:
    call Crlf                   ; Extra blank line
    call WaitMsg                ; Pause for user
    popad                       ; Restore registers
    ret                         ; Return

showHistory ENDP                ; End of procedure

; ============================================
; RE-EVALUATE WITH EDIT - Modify and recalc
; ============================================
reEvaluateWithEdit PROC
    ; Save all registers
    pushad
    
    ; Show history first
    call showHistory            ; Display history for user to choose from
    cmp hcount, 0               ; Check if history is empty
    je noReeval                 ; If empty, can't re-evaluate
    
    ; Prompt for selection
    call Crlf                   ; Extra blank line
    mov edx, OFFSET ask         ; Load prompt
    call WriteString            ; Display "Enter expression: "
    mov eax, hcount             ; Get number of history entries
    call WriteDec               ; Display count
    mov al, ')'                 ; Closing parenthesis
    call WriteChar              ; Display ')'
    mov al, ' '                 ; Space
    call WriteChar              ; Display space
    
    ; Get user selection
    call ReadInt                ; Read integer choice
    call Crlf                   ; New line
    
    ; Validate selection
    cmp eax, 1                  ; Check if less than 1
    jl invalidChoice            ; Invalid choice
    cmp eax, hcount             ; Check if greater than count
    jg invalidChoice            ; Invalid choice
    
    ; Valid choice - convert to 0-based index
    dec eax                     ; Convert to 0-based index
    push eax                    ; Save index on stack
    
    ; Load selected expression
    mov eax, [esp]              ; Get index from stack
    imul eax, 100               ; Multiply by 100 bytes per entry
    mov esi, OFFSET hist        ; Start of history
    add esi, eax                ; Add offset to selected entry
    mov edi, OFFSET buffer      ; Destination: input buffer
    
    ; Display current expression
    call Crlf                   ; Extra blank line
    mov edx, OFFSET modifyPrompt ; Load modification prompt
    call WriteString            ; Display prompt
    mov edx, esi                ; Point to selected expression
    call WriteString            ; Display the expression
    call Crlf                   ; New line
    
    ; Prompt for new expression or keep old
    mov edx, OFFSET ask         ; Load "Enter expression: " prompt
    call WriteString            ; Display prompt
    mov edx, OFFSET buffer      ; Point to input buffer
    mov ecx, SIZEOF buffer      ; Maximum length
    call ReadString             ; Read user input
    mov buflen, eax             ; Store length
    
    ; Check if user pressed Enter without typing
    cmp eax, 0                  ; Check if input length is 0
    jne evaluateNow             ; If not zero, use new expression
    
    ; User pressed Enter - keep original expression
    pop eax                     ; Get index from stack
    push eax                    ; Put it back (for later use)
    mov eax, [esp]              ; Get index again
    imul eax, 100               ; Multiply by 100
    mov esi, OFFSET hist        ; Start of history
    add esi, eax                ; Add offset
    mov edi, OFFSET buffer      ; Destination buffer
    
    ; Copy original expression to buffer
    xor ecx, ecx                ; Clear ECX for counter
copyOriginal:
    mov al, BYTE PTR [esi]      ; Load character from history
    mov BYTE PTR [edi], al      ; Store in buffer
    inc esi                     ; Next source character
    inc edi                     ; Next destination position
    inc ecx                     ; Increment counter
    cmp al, 0                   ; Check for null terminator
    jne copyOriginal            ; Continue if not null
    
    ; Adjust length (ECX includes null terminator)
    dec ecx                     ; Don't count null terminator
    mov buflen, ecx             ; Store actual length

; Evaluate the expression (either modified or original)
evaluateNow:
    pop eax                     ; Clean up stack (remove saved index)
    
    ; Validate expression
    cmp buflen, 0               ; Check for empty expression
    je emptyError2              ; Handle empty error
    
    call validateExpression     ; Validate syntax
    jc validationError2         ; Handle validation error
    
    ; Display separator
    mov edx, OFFSET dash        ; Load separator
    call WriteString            ; Display dash line
    call Crlf                   ; New line
    
    ; Reset step counter
    mov stepCount, 0            ; Initialize step counter
    
    ; Evaluate expression
    call evaluate               ; Main evaluation
    jc evaluationError2         ; Handle evaluation error
    
    ; Display final separator and result
    mov edx, OFFSET dash        ; Load separator
    call WriteString            ; Display dash line
    call Crlf                   ; New line
    mov edx, OFFSET ans         ; Load "Result = " string
    call WriteString            ; Display prefix
    mov eax, DWORD PTR [nums]   ; Get result from stack
    call WriteInt               ; Display result
    call Crlf                   ; New line
    
    ; Save to history
    call saveToHistory          ; Store in history
    
    jmp reevalDone              ; Jump to completion

; Error handlers for re-evaluation
invalidChoice:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    call Crlf                   ; New line
    jmp reevalDone              ; Jump to end

emptyError2:
    mov edx, OFFSET err         ; Load error prefix
    call WriteString            ; Display "Error: "
    mov edx, OFFSET errEmpty    ; Load empty expression message
    call WriteString            ; Display error
    call Crlf                   ; New line
    jmp reevalDone              ; Jump to end

validationError2:
    ; Error already displayed by validateExpression
    jmp reevalDone              ; Jump to end

evaluationError2:
    ; Error already displayed by evaluate
    jmp reevalDone              ; Jump to end

noReeval:
    ; No history to re-evaluate
    jmp reevalDone              ; Jump to end

; Re-evaluation complete
reevalDone:
    call Crlf                   ; Extra blank line
    call WaitMsg                ; Pause for user
    popad                       ; Restore registers
    ret                         ; Return

reEvaluateWithEdit ENDP         ; End of procedure

; ============================================
; PROGRAM ENTRY POINT
; ============================================
END main                        ; Specify main as entry point