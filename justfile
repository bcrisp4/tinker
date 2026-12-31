set shell := ["mise", "exec", "--", "bash", "-euo", "pipefail", "-c"]

default:
    @just --list

# Install pinned tools after trusting mise.toml.
setup:
    mise install
    just doctor

doctor:
    scripts/doctor

generate:
    xcodegen generate --no-env

build:
    scripts/xcode build -configuration Debug

release:
    scripts/xcode build -configuration Release

# Use "just run demo" to work without credentials.
run mode="direct": build
    scripts/run {{quote(mode)}}

format:
    xcrun swift-format format -i -r App UITests LiveUITests UIFlows Runtime/{Package.swift,Sources,Tests}

lint:
    xcrun swift-format lint --strict -r App UITests LiveUITests UIFlows Runtime/{Package.swift,Sources,Tests}
    swiftlint lint --strict --quiet App UITests LiveUITests UIFlows Runtime/{Package.swift,Sources,Tests}
    scripts/check-core
    shellcheck scripts/*
    actionlint .github/workflows/*.yml
    zizmor --offline .github/workflows

secrets:
    gitleaks git --redact --no-banner --staged
    gitleaks git --redact --no-banner --log-opts=HEAD

test:
    scripts/test

test-contrast:
    scripts/test-contrast

test-ui:
    scripts/test-ui

# Run the two runtime sanitizers separately.
sanitize:
    scripts/test --sanitize=address
    scripts/test --sanitize=thread

check: lint test build

# Includes interactive Mac tests. Requires the active desktop.
verify: doctor check secrets release test-contrast test-ui

# Opt in to four unsandboxed Direct prompts with your configured Pi provider. May incur charges.
verify-live:
    scripts/verify-live
