# CloudMart Documentation, Submission Guide, and Final Deliverables

This file explains what documentation your group should create, what to submit, and what final deliverables should be ready for the assignment.

## Do we need documentation?
Yes. For a project like CloudMart, you should include both technical documentation and team/project delivery documents.

### Why documentation is needed
- shows you understand the architecture and design
- explains how to run the system locally and in the cloud
- helps markers verify the work and test the system
- proves who did what in the team

## Recommended separate documents
Create the following markdown files under `docs/`:

1. `docs/team-member-plans.md`
   - overview of roles and the team split
   - links to each member’s detailed plan

2. `docs/member1-frontend-plan.md`
   - detailed frontend assignment and tasks

3. `docs/member2-product-service-plan.md`
   - detailed product-service assignment and tasks

4. `docs/member3-order-service-plan.md`
   - detailed order-service assignment and tasks

5. `docs/member4-user-service-plan.md`
   - detailed user-service assignment and tasks

6. `docs/member5-notification-and-infra-plan.md`
   - detailed notification service, infra, deployment, and monitoring tasks

7. `docs/project-documents-and-submission.md`
   - this file: submission guide, required documents, final deliverables

## What else to document
Include these additional documents if your group has time:

- `docs/deployment-guide.md`
  - how to deploy the system to Kubernetes or cloud
  - how to configure environment variables, secrets, and services

- `docs/architecture.md`
  - architecture overview, service interactions, and technology decisions
  - diagrams, sequence flow, and adapter patterns

- `docs/test-plan.md`
  - what manual or automated tests you ran
  - how to verify each service and end-to-end flow

- `docs/ci-cd-guide.md`
  - CI/CD pipeline design and commands
  - how to build, test, and deploy automatically

- `docs/monitoring-and-security.md`
  - health checks, logging, alerts, and security controls
  - network policy and secrets guidance

## What you should submit
Submit a package that includes:

- Complete Git repository or zipped project folder
- `README.md` with quick start and project summary
- `docs/` folder with team plans and submission guide
- Source code for all 5 services under `services/`
- Kubernetes manifests under `k8s/`
- Docker-related files and `docker-compose.yml`
- Any Terraform or cloud infrastructure files if used

If your assignment asks for a report or presentation, include:
- Project summary and architecture overview
- Technology choices and cloud adapters used
- Team roles and who completed what
- Deployment approach and testing results

## Final deliverables information
These are the final deliverables your team should be ready to present or submit.

### Code deliverables
- `services/frontend` and its Dockerfile
- `services/product-service`, `services/order-service`, `services/user-service`, `services/notification-service`
- working Docker images or container build definitions
- Kubernetes manifests in `k8s/`
- Terraform / infrastructure code if required

### Documentation deliverables
- `README.md` with how to run locally
- `docs/team-member-plans.md`
- `docs/project-documents-and-submission.md`
- detailed member plans in `docs/member*.md`
- optional architecture, deployment, test, and CI/CD docs

### Demo and testing deliverables
- simple end-to-end demo script or checklist
- example API commands for key flows
- evidence that the system works: screenshots, curl commands, or logs
- health or readiness checks for deployed services

### Submission checklist
- [ ] All service code is present and builds correctly
- [ ] Docker images build and run locally
- [ ] Kubernetes manifests deploy successfully
- [ ] Backend APIs are documented and testable
- [ ] Team roles and contributions are clearly written
- [ ] Submission package includes the correct files
- [ ] Any required report or presentation slides are completed

## How to use this guide
- Save this file as `docs/project-documents-and-submission.md`
- Share it with your group so everyone knows what to include
- Use the checklist at the end to verify before submission
- Reference it in your main project README if needed
