# How AI Was Used

This project was built with **Claude Code**, an AI coding tool by Anthropic. AI did a large part of the technical work. This page explains who did what.

| Area | Author | Claude Code |
|---|---|---|
| Goals and scope | Chose the dataset, the audience and the project phases | Suggested details |
| Business rules | Set the main rules: how sales, late orders and repeat customers are defined, and no claims about profit or causes | Applied the rules and proposed extra ones, such as minimum group sizes |
| Python and SQL | Set the requirements | Wrote the code and the validation checks |
| Dashboard | Set the pages, metrics and visual style, with reference images | Built the data model, DAX measures and pages, and tested them in Power BI Desktop |
| Findings and recommendations | Asked the business questions and set the limits on what can be claimed | Ran the analysis and drafted the findings and recommendations |
| Documents | Set the structure and language level | Wrote the drafts |

## How the results were checked

- The main results were calculated twice, in SQL and in Python, and compared.
- The scripts stop with an error if a check fails.
- 1,667 values from the dashboard's data model were compared with SQL. All of them matched.
- The raw files were compared with their original checksums. They did not change.

Claude Code also wrote and ran these checks. They confirm that the numbers are consistent, but they do not replace a review by another analyst.

No data was created by AI. Every number comes from the Olist dataset.
