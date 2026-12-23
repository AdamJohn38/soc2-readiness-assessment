# SOC 2 Type II Readiness Assessment: Neon Canyon Financial

> **Neon Canyon Financial is a fictional company.** The people, systems and findings were created for this portfolio project. The evidence comes from a home lab, not from a real client or audit.

This project prepares a 90-person Las Vegas fintech for its first SOC 2 Type II audit. It covers Security, Availability and Confidentiality, and maps every control to NIST SP 800-53 Rev 5 and PCI DSS v4.0.1.

**Result:** not ready yet. If the high-risk gaps are closed by May 14, 2027, a 6-month observation period can run from June 1 to November 30, 2027.

| Measure | Result |
| --- | --- |
| Controls assessed | 41 |
| Designed / partly designed / missing | 13 / 21 / 7 |
| Gaps ranked by risk | 28 (12 high, 15 medium, 1 low) |
| Auditor evidence requests | 42 |
| Sample evidence sets | 5 |

## Deliverables

| File | What it is |
| --- | --- |
| [System description](docs/system-description.pdf) | One page: scope, systems and data, and Trust Services Criteria |
| [Leadership memo](docs/readiness-memo.pdf) | One page: top 5 gaps, target audit window and decisions needed |
| [Control matrix workbook](controls/control-matrix.xlsx) | Four tabs: control matrix, gap assessment, remediation plan and evidence requests |
| [CISO Assistant export](controls/ciso-assistant-controls.xlsx) | The same 41 controls, exported from the GRC platform |

## Sample evidence

Each set answers one request from the evidence list (PBC, "provided by client").

| Request | Controls | What it shows | Built with |
| --- | --- | --- | --- |
| [PBC-07](evidence/PBC-07-security-training) | NC-05 | Phishing simulation: 7 sent, 2 clicked, 1 reported, plus a training roster | Gophish, Mailpit |
| [PBC-20](evidence/PBC-20-password-and-mfa) | NC-18, NC-19 | Password and lockout policy before and after, and MFA on every account | Active Directory, Gitea |
| [PBC-23](evidence/PBC-23-access-review) | NC-22 | Access review of 8 users, with 3 removals proven by security log events | Active Directory |
| [PBC-35](evidence/PBC-35-change-management) | NC-14, NC-34 | A change from ticket to pull request, independent approval and merge | Gitea |
| [PBC-41](evidence/PBC-41-backup-and-restore) | NC-40 | Two backups, each restored in an isolated container and checked | Docker, PowerShell, SQLite |

The training roster is a mock-up, and its rows say so. The other files are output from the lab systems, except the access review spreadsheet, which records the reviewer's decisions.

## Judgment calls

- **One clean review is not an operating control.** The first access review removed three people's excess access, but NC-22 stays "partly designed" until a second quarterly review is done.
- **Reviewers cannot approve themselves.** In the first version of the access review, the VP of Security had approved her own access. The CEO re-reviewed that row, and the correction is recorded in the file's review log instead of being edited out.
- **Lab results do not raise company ratings.** The lab shows what good evidence looks like. Except for NC-22, ratings reflect the fictional company's own environment.
- **An open observation is recorded, not hidden.** The new password policy still has a password history of 0.

## Tools

CISO Assistant (Community Edition), Docker, Windows Server 2025 with Active Directory in VirtualBox, Gitea, Gophish, Mailpit, PowerShell and SQLite.

The backup and restore test is scripted in [`scripts/neon-canyon-backup.ps1`](scripts/neon-canyon-backup.ps1).

## Framework text

Controls refer to SOC 2, NIST and PCI DSS requirements by number and describe them in original wording. The AICPA's Trust Services Criteria text is not included.

## What I learned 

This project seemed daunting at first, because most of the tools were completely new to me. I learned the most from CISO Assistant. I used video tutorials to build a foundation, then learned by doing: navigating the platform, linking evidence to controls, and deciding whether that evidence was enough to call a control satisfactory.

The biggest lesson was that having evidence isn't the same as having a working control. My first access review found three people with access they shouldn't have had. It also had a flaw of its own, because the reviewer had approved her own access. Correcting that taught me to question the evidence, not just collect it. 
