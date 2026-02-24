# Expression-Evaluator

A fully-featured integer expression evaluator written in **x86 32-bit Assembly** (MASM) using the Irvine32 library. It parses and evaluates mathematical expressions entered at runtime, shows step-by-step stack states during evaluation, maintains a history of past calculations, and supports re-evaluation with optional editing.

---

## Features

- **Expression evaluation** with correct operator precedence (`*` and `/` before `+` and `-`)
- **Parentheses support** for grouping sub-expressions
- **Unary minus** — e.g., `-3`, `-(4+2)`, `5*(-1)`
- **Multi-digit integers** with overflow detection
- **Step-by-step display** of the number stack and operator stack during evaluation
- **History** — stores the last 10 expressions and their results
- **Re-evaluate / Modify** — pick any past expression, optionally edit it, and re-run it
- **Clear history** — reset stored calculations in one keystroke
- **Comprehensive error handling** — distinct messages for each error condition

---

## Error Handling

| Error | Cause |
|---|---|
| `Empty expression` | User pressed Enter without typing anything |
| `Invalid character` | A character outside `0–9`, `+-*/()`, and spaces |
| `Consecutive operators` | Two operators in a row, e.g., `5++3` |
| `Unmatched parentheses` | Mismatched `(` or `)` |
| `Division by zero` | Attempted division by `0` |
| `Number too large` | Integer exceeds 32-bit signed range (> 2,147,483,647) |
| `Stack error` | Internal imbalance — expression could not resolve to a single value |

---

## Menu Options

```
COMPLETE EXPRESSION EVALUATOR
==============================

1. Calculate
2. History
3. Re-evaluate/Modify
4. Clear History
5. Exit
Choice:
```

---

## Example Session

```
Enter expression: (3 + 5) * 2 - 4 / 2
----------------------------
Step 1:  Numbers: 3          Operators: (
Step 2:  Numbers: 3 5        Operators: ( +
Step 3:  Numbers: 8          Operators:
...
----------------------------
Result = 14
```

---

## Requirements

| Requirement | Details |
|---|---|
| Assembler | **MASM** (Microsoft Macro Assembler) |
| Architecture | x86 32-bit (`IA-32`, `.386`) |
| Memory model | Flat, `stdcall` calling convention |
| Library | **Irvine32** (for I/O: `ReadString`, `WriteString`, `WriteInt`, etc.) |
| OS | Windows (uses `ExitProcess` from the Windows API) |
| Stack size | 4096 bytes |

> **Irvine32** is available as part of Kip Irvine's *Assembly Language for x86 Processors* textbook package. You must have `Irvine32.inc` and `Irvine32.lib` configured in your build environment.

---

## Building & Running

### Using Visual Studio / MASM (recommended)

1. Open **Visual Studio** with MASM support installed.
2. Create a new **Empty Project** and set the platform to **x86**.
3. Add `Expression_evaluator.asm` to the project.
4. Make sure `Irvine32.lib` is listed under **Linker → Input → Additional Dependencies**.
5. Set the include path for `Irvine32.inc` under **VC++ Directories → Include Directories**.
6. Build and run (`Ctrl+F5`).

### Using the Command Line (ml.exe)

```bash
ml /c /coff Expression_evaluator.asm
link /subsystem:console Expression_evaluator.obj Irvine32.lib kernel32.lib
Expression_evaluator.exe
```

---

## Project Structure

```
Expression_evaluator.asm   ← Single-file source (all code and data)
README.md
```

### Key Procedures

| Procedure | Description |
|---|---|
| `main` | Entry point — displays menu and dispatches choices |
| `evaluateExpression` | Prompts for input, validates, evaluates, and saves result |
| `validateExpression` | Scans the buffer for invalid characters and syntax errors |
| `evaluate` | Core shunting-yard parser — builds number and operator stacks |
| `readNumber` | Reads a multi-digit integer from the buffer with overflow detection |
| `handleOperator` | Applies operator precedence rules and detects unary minus |
| `applyOperation` | Pops two operands and one operator, computes the result |
| `getPrecedence` | Returns precedence level (`1` for `+`/`-`, `2` for `*`/`/`) |
| `saveToHistory` | Copies expression and result into the history buffers |
| `showHistory` | Lists all stored expressions and results |
| `reEvaluateWithEdit` | Loads a history entry, optionally edits it, and re-evaluates |

---

## Algorithm

The evaluator uses a classic **two-stack (shunting-yard)** approach:

1. **Scan** the input left to right.
2. **Digits** → parse the full number and push onto the *number stack*.
3. **Operators** → while the top of the *operator stack* has equal or higher precedence, pop and apply; then push the current operator.
4. **`(`** → push directly onto the operator stack.
5. **`)`** → pop and apply operators until `(` is found; discard the `(`.
6. **End of input** → apply all remaining operators on the stack.
7. The single value remaining on the number stack is the result.

---

## Limitations

- **Integer arithmetic only** — no floating-point support.
- Maximum expression length: **100 characters**.
- History capacity: **10 entries**.
- Numbers are 32-bit signed integers (`-2,147,483,648` to `2,147,483,647`).
- Windows only (depends on `ExitProcess` and Irvine32 Windows I/O).
## License

This project is provided for educational purposes. Feel free to use and modify it for learning x86 assembly programming.
