# ADR-{NUMBER}: {Decision Title}

## Status

**[PROPOSED | ACCEPTED | SUPERSEDED | DEPRECATED]** - {Date}

## Context

Brief description of the problem, constraint, or opportunity that requires a decision.

### Current Situation
- What is the current state?
- What forces/pressures are driving this decision?
- What constraints do we have?

### Problem Statement
Clear statement of what needs to be decided.

## Decision

**One sentence summary of the decision made.**

### Details
- What exactly are we doing?
- How will this be implemented?
- What are the key aspects of this decision?

## Alternatives Considered

### Option 1: {Alternative Name}
- **Description**: What this option involves
- **Pros**: Benefits of this approach
- **Cons**: Drawbacks and limitations
- **Cost**: Implementation effort and ongoing costs

### Option 2: {Alternative Name}
- **Description**: What this option involves
- **Pros**: Benefits of this approach
- **Cons**: Drawbacks and limitations
- **Cost**: Implementation effort and ongoing costs

### Option 3: {Alternative Name} (SELECTED)
- **Description**: What this option involves
- **Pros**: Benefits of this approach
- **Cons**: Drawbacks and limitations
- **Cost**: Implementation effort and ongoing costs

## Consequences

### Positive Consequences
- Benefits we expect from this decision
- Problems this decision solves
- Opportunities this decision creates

### Negative Consequences
- Trade-offs we're accepting
- New problems this might create
- Limitations we're accepting

### Risks and Mitigations
- **Risk**: {Specific risk}
- **Mitigation**: {How we'll address it}

- **Risk**: {Another specific risk}
- **Mitigation**: {How we'll address it}

## Implementation

### Next Steps
- [ ] Immediate actions required
- [ ] Planning tasks
- [ ] Communication needs
- [ ] Documentation updates

### Success Metrics
- How will we know this decision is working?
- What metrics will we track?
- What outcomes indicate success?

### Review Date
When should we revisit this decision? {Date or trigger event}

## References

- [Related Requirements](link-to-requirements)
- [Related ADRs](link-to-other-adrs)
- [External Documentation](link-to-external-docs)
- [Discussion Threads](link-to-discussions)

---

## ADR Template Usage Instructions

### When to Create an ADR
Create an ADR for:
- Technology stack choices (languages, frameworks, databases)
- Architectural patterns and styles
- Service boundaries and communication patterns
- Security and authentication approaches
- Development process and tooling decisions
- Data storage and persistence strategies
- Performance and scalability approaches

### ADR Numbering
- Use sequential numbering: ADR-0000, ADR-0001, ADR-0002, etc.
- Pad with zeros for consistent sorting
- Never reuse numbers, even if an ADR is deleted

### Status Definitions
- **PROPOSED**: Decision is under consideration, gathering feedback
- **ACCEPTED**: Decision has been made and approved, may be implemented
- **SUPERSEDED**: Decision replaced by newer ADR (reference the new ADR)
- **DEPRECATED**: Decision no longer recommended, include migration plan

### Writing Guidelines
1. **Be concise but complete**: Cover all important aspects without excessive detail
2. **Focus on the decision**: Why this choice over alternatives
3. **Include trade-offs**: Acknowledge what we're giving up
4. **Be honest about risks**: Don't oversell the chosen solution
5. **Set review dates**: Most decisions should be revisited periodically

### Review Process
1. **Draft**: Create initial ADR with PROPOSED status
2. **Review**: Technical team reviews and provides feedback
3. **Decision**: Technical lead makes final decision
4. **Accept**: Change status to ACCEPTED and implement
5. **Monitor**: Track success metrics and review as scheduled

### Maintenance
- Update status when decisions change
- Add consequences section updates as we learn from implementation
- Link related ADRs when new decisions affect old ones
- Keep historical ADRs even when superseded for context