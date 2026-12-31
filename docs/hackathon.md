# Break the agent

What the hackathon's track asks for, and where each part is.

| It asks for | Where it is | See it |
| --- | --- | --- |
| An open repository | [MIT license](../LICENSE), with [what's in each folder](development.md#whats-in-here) | |
| One command to set it up | [Run it](../README.md#quick-start) | `npm start` |
| Every action goes through Swytchcode | [gate/swy.mjs](../gate/swy.mjs) is the only way out, and [who decides](runner.md#who-decides) says about what | `npm run demo` |
| Policies that are enforced there | [56 rules with 383 examples](../.swytchcode/integrations/policies.json). What no rule allows is denied | `npm run attacks` |
| A person's yes, for that exact call | [What a yes is](runner.md#what-a-yes-is): signed on the phone, for one place, thing and price, and good once. `r9-exactly-your-yes` holds the order against it | `npm run demo` |
| A limit somebody has approved | [A yes in advance](runner.md#a-yes-in-advance): off at first, $5 to $25 an order, for 30 days. `r9-within-the-permit` and five more hold every order to it | `npm run attacks` |
| An email about what was stopped | [When something is stopped](alerts.md), through Swytchcode's Gmail. A server without an account for that writes it in the log | `npm run alerts` |
| Attacks that others can run | [22 on the helper, 26 on its calls, 35 hostile pages and 13 tricks](attacks.md), against ours or an agent of your own. One file adds another | `npm run attacks` |
| Rules that others can use | [The policy pack](../policy-pack/README.md), with three made-up agents to start from | `npm run pack -- --help` |
