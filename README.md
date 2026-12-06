<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:1E1B4B,35:4C1D95,70:0891B2,100:F59E0B&height=300&section=header&text=CaseSphere&fontSize=88&fontColor=FFFFFF&fontAlignY=42&animation=fadeIn&desc=COURT%20CASE%20REGISTRY%20%E2%80%A2%20DATABASE%20ENGINEERING&descSize=17&descAlignY=66&descColor=FDE68A" width="100%"/>

<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=600&size=22&duration=3200&pause=900&color=22D3EE&center=true&vCenter=true&width=760&height=60&lines=CaseSphere+%E2%80%94+Court+Case+Registry;Structured.+Secure.+Reliable.;Database+Engineering+Project;PostgreSQL-Powered+Court+Case+Management" alt="CaseSphere typing animation"/>

<br/>

<img src="https://img.shields.io/badge/POSTGRESQL%2016-336791?style=for-the-badge&logo=postgresql&logoColor=white"/>
<img src="https://img.shields.io/badge/E--R%20MODELLING-0891B2?style=for-the-badge"/>
<img src="https://img.shields.io/badge/3NF-059669?style=for-the-badge"/>
<img src="https://img.shields.io/badge/TEAM%20OF%206-F59E0B?style=for-the-badge&labelColor=1E1B4B"/>

<br/><br/>

[**About**](#about) · [**Features**](#features) · [**Architecture**](#architecture) · [**Database**](#database) · [**Setup**](#setup) · [**Team**](#team)

</div>

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="about"></a>
## `01` — About

**CaseSphere** models a **court case registry** (Idea 2, *"Wearing Many Hats"*, from the course's Information Modelling brief): cases, parties, lawyers, judges, hearings, documents, rulings and appeals.

> One person can be a plaintiff in one case, a witness in another and a judge in a third. Cases can be appealed, retried, merged or split, rulings can be amended or overturned, and some cases are confidential.

The goal is to turn this story into an E-R model, normalized relational tables, a PostgreSQL database, sample data and queries that prove it works.

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="features"></a>
## `02` — Key Features

<table>
<tr>
<td width="33%" valign="top">

#### 🎭 Many hats
A party is a person or an organization, and the role is a record per case, so one person can hold several roles.

</td>
<td width="33%" valign="top">

#### 🔗 Case links
Appeal, retrial, merge and split are typed, dated links between cases.

</td>
<td width="33%" valign="top">

#### ⚖️ Rulings
Rulings can amend or overturn earlier rulings.

</td>
</tr>
<tr>
<td width="33%" valign="top">

#### 🏛️ Courts & panels
Courts, chambers and judge panels with one presiding judge.

</td>
<td width="33%" valign="top">

#### 📄 Documents
Documents belong to a case and keep numbered versions.

</td>
<td width="33%" valign="top">

#### 🔒 Confidentiality
Four confidentiality levels control what each role can see.

</td>
</tr>
</table>

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="architecture"></a>
## `03` — Architecture

A database project delivered in stages, one owner per stage:

```mermaid
flowchart LR
    P1([1 · Analysis]):::p1 --> P2[2 · E-R Model]:::p2
    P2 --> P3[3 · Logical Model]:::p3
    P3 --> P4[4 · DDL & Rules]:::p4
    P4 --> P5[5 · Data & Queries]:::p5
    P5 --> P6([6 · Docs & Delivery]):::p6

    classDef p1 fill:#4C1D95,stroke:#C4B5FD,color:#FFFFFF
    classDef p2 fill:#6D28D9,stroke:#DDD6FE,color:#FFFFFF
    classDef p3 fill:#0E7490,stroke:#67E8F9,color:#FFFFFF
    classDef p4 fill:#0891B2,stroke:#A5F3FC,color:#FFFFFF
    classDef p5 fill:#059669,stroke:#6EE7B7,color:#FFFFFF
    classDef p6 fill:#D97706,stroke:#FDE68A,color:#FFFFFF
```

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="database"></a>
## `04` — Database Design

- **Conceptual model:** E-R diagram with every relationship written as two sentences
- **Logical model:** relational tables in 3NF with primary and foreign keys
- **Business rules:** enforced with `CHECK` constraints, foreign keys, a partial unique index and triggers
- **Security:** confidentiality levels on cases and documents, mapped to roles

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

## `05` — Technology

<div align="center">

<img src="https://img.shields.io/badge/PostgreSQL%2016-336791?style=for-the-badge&logo=postgresql&logoColor=white"/>
<img src="https://img.shields.io/badge/SQL-4C1D95?style=for-the-badge"/>
<img src="https://img.shields.io/badge/PL%2FpgSQL-6D28D9?style=for-the-badge"/>
<img src="https://img.shields.io/badge/Mermaid-FF3670?style=for-the-badge&logo=mermaid&logoColor=white"/>

</div>

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="setup"></a>
## `06` — Setup

Requires PostgreSQL 16. Create an empty database, then run the scripts in order:

```bash
psql -d casesphere -f sql/01_schema.sql
psql -d casesphere -f sql/02_data.sql
psql -d casesphere -f sql/03_queries.sql > outputs/queries_out.txt
psql -d casesphere -f sql/04_negative_tests.sql   # errors here are expected
```

<!-- VERIFY: folder paths and database name against the repository -->

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

<a id="team"></a>
## `07` — Team

| | Member | Role |
|:-:|:--|:--|
| <img src="https://img.shields.io/badge/01-4C1D95?style=flat-square"/> | <!-- name --> | Analysis & Solution Document |
| <img src="https://img.shields.io/badge/02-6D28D9?style=flat-square"/> | <!-- name --> | Conceptual Model (E-R) |
| <img src="https://img.shields.io/badge/03-0E7490?style=flat-square"/> | <!-- name --> | Logical Model & Normalization |
| <img src="https://img.shields.io/badge/04-0891B2?style=flat-square"/> | <!-- name --> | DDL & Business Rules |
| <img src="https://img.shields.io/badge/05-059669?style=flat-square"/> | <!-- name --> | Data, Queries & Logging |
| <img src="https://img.shields.io/badge/06-D97706?style=flat-square"/> | <!-- name --> | Quality, Documentation & Delivery |

<img src="https://capsule-render.vercel.app/api?type=rect&color=0:1E1B4B,30:4C1D95,65:0891B2,100:F59E0B&height=3&section=header" width="100%"/>

## `08` — Documentation

<!-- Add links to the solution document, E-R diagram and problems log once their paths are confirmed. -->

The initial design draft was produced with the help of an AI tool (Claude), as stated in the team plan.

<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:F59E0B,40:0891B2,75:4C1D95,100:1E1B4B&height=150&section=footer&text=CaseSphere&fontSize=32&fontColor=FFFFFF&fontAlignY=68&animation=fadeIn" width="100%"/>

</div>
