# Project Notes

Meeting notes and design decisions for the release.

## Goals

Ship a faster outline view for long markdown files.

## Design

### Parsing

Headers are read from the buffer on save.
Fenced code is skipped, so shell comments stay out of the outline.

```bash
# this is a comment, not a header
echo "hello"
```

### Rendering

The outline is written without leaving the text window.

## Open Questions

- Should the outline follow the cursor?
- Do we need setext headers?

# Appendix

## References

Links and reading list.
