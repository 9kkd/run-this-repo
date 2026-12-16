# Security policy

run-this-repo exists to keep untrusted code away from your machine, so a way around
it is the most important kind of bug.

## Please report privately

- A way for repository code to run **outside** the sandbox (during fetch, inspection, or run).
- A way to read host files, environment variables, or credentials from inside the sandbox.
- Repository content that makes Claude weaken or skip the sandbox (prompt injection).

Use GitHub's **Report a vulnerability** button under this repository's *Security* tab.
Please do not open a public issue for these. Include the smallest repository or file
that reproduces it.

## Not a vulnerability

- A malicious pattern the static inspector misses — open a normal issue with the
  "New red flag" form (fixtures must be inert).
- Known limits listed in [references/safety-model.md](references/safety-model.md),
  such as network access during the install phase.
