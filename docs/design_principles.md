# Design Principles

1. **Safety first**  
   Lettuce never rewrites history or force-switches the root checkout.

2. **Determinism**  
   Preview is rebuilt from scratch with `base + branch` every time.

3. **Idempotency**  
   Commands can be re-run without corrupting state or duplicating work.

4. **Local-first**  
   Everything is derived from local git state; network access is optional.

5. **Small modules**  
   Shell scripts remain readable, auditable, and easy to test.
