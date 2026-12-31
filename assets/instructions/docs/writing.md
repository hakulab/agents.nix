# Writing

Rules for prose phrasing, structure, Markdown, and punctuation across all languages.

## Phrasing

@phrasing@

Avoid these tics, which illustrate failures of the phrasing guidance:

@proseTics@

## Structure

Choose a structure that helps the reader understand, compare, or act, whether in replies or documents: use prose for explanations, bullets for parallel options or requirements, numbered lists for sequences, tables for comparing items across the same fields, and headings where they aid navigation.

To keep the text scannable, break a long or dense paragraph covering multiple points or conditions into a list or nested list, and promote a long or deeply nested list into subheadings. Leave a short, cohesive paragraph as prose when a list adds nothing.

## Markdown

- Generate any table of contents with the repository's tooling.
- If any list item contains a nested list, a second paragraph, or a code block, make the entire list loose by leaving a blank line between items and before each nested part.
- Keep lists of single-paragraph items tight, even when nested in a loose list.
- Keep a table readable in raw source as well as rendered, and factor shared types or constraints into prose above the table when every row would repeat them. When its cells would carry whole sentences, give each item a heading and list its fields under bold labels.
- Reserve inline code for short identifiers, literals, single-flag tokens, and brief command references so prose and table cells stay scannable without awkward wraps. Move standalone copy-pasteable commands, multi-flag invocations, composite type definitions, and config snippets into fenced code blocks.
- Use inline links by default. Use reference links when explicitly requested or when long URLs make table columns too wide in source. When a repository already uses reference links or has tables that need them, use reference links consistently across all documentation files in the repository.

## Punctuation

- Put spaces around connector symbols that separate distinct words or phrases: `/`, arrows (`→`, `←`, `↔`, `⇒`, `⇔`), and comparison operators (`≤`, `≥`, `≠`), as in `"Read / Write"`, `"Speed ↔ Intelligence"`, `"low → high"`, and `"size ≥ 4"`.

  - Omit spaces in abbreviations, compound terms, and tight notation (`"I/O"`, `"TCP/IP"`, `"k≥0"` as a math constraint, `"2x"` as a multiplier), and in single-character UI labels (`←/→`).

- Use logical punctuation: place commas and periods outside closing quotation marks (`"foobar",`).

- End every complete sentence with a period, including the last one, and omit the period on a noun-phrase fragment. Keep every table column and sibling list consistent in form without mixing styles or mechanically adding or stripping periods.

- When discussing punctuation marks, put them in code spans (`、；：`, `「」`, `——`). Leave them unformatted when they simply punctuate an example.
