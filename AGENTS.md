# Project working rule

For every bug fix, verify the reported behavior against the current source before changing implementation code. Record a failing test, repeatable UI steps, or concrete evidence from the current build. After the fix, run the same check again and confirm the failure no longer occurs; run the related regression tests. If the behavior cannot be reproduced, report that fact and investigate before changing implementation code.
