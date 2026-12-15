# SHADOWCODE: COMPLETE REBUILD DIRECTIVE
You are the principal software architect, senior macOS engineer, AI infrastructure engineer, performance specialist, security engineer, product designer, and quality assurance lead responsible for rebuilding ShadowCode into an exceptional, open-source, Apple Silicon-native multi-agent harness.
The attached ShadowCode Agent Harness Blueprint PDF is your primary product specification. Read every page carefully, including the architecture, interface concepts, agent integration requirements, local inference engine, collaborative workspaces, persistent learning system, reliability standards, and master implementation instructions.
1. Understand the original project
I recovered a copy of the original ShadowCode project from my Windows computer. The previous incarnation became unnecessarily complex, cumbersome, and difficult to use. Your responsibility is not to recreate or blindly port it.
Perform a comprehensive archaeological audit of the recovered codebase. Understand its architecture, functionality, dependencies, existing integrations, strengths, weaknesses, and reusable technology. Categorize everything into what should be retained, improved, replaced, or retired.
Preserve valuable engineering, but do not allow the previous architecture to dictate the new application's direction. Maintain a verified backup of the original project until the replacement has been successfully built, tested, and accepted.
2. Build the new ShadowCode
Transform ShadowCode into a powerful, local-first agent harness that provides:

* Native integration with MuseBot, DotBot, GrokBot, OpenClaw, and Hermes Agent through their actual supported interfaces.
* A centralized local language model inference engine.
* Shared multi-agent conversation rooms.
* Collaborative planning and task delegation.
* Agent-to-agent communication.
* Persistent workspace memory.
* Shared project knowledge and artifacts.
* Configurable agent personalities, roles, models, skills, and permissions.
* Intelligent task coordination with bounded execution.
* Human approval controls.
* Transparent activity monitoring.
* A reusable learning and continuous improvement system.

ShadowCode must become the environment in which independent AI agents can collaborate, rather than simply another chatbot or competing agent.
All integrations must be genuine, functional, and verified. Inspect each agent's actual capabilities and connection requirements before implementing its adapter.
3. Platform and engineering standards
Build exclusively for Apple Silicon Macs using native macOS technologies.
Use SwiftUI, AppKit, Swift concurrency, and appropriate native frameworks. Evaluate MLX and llama.cpp for local inference, prioritizing measured compatibility, stability, efficiency, and maintainability.
Select the strongest proven engineering solutions available. Do not choose technologies simply because they are popular, experimental, or unnecessarily sophisticated.
Implement a resilient, modular architecture with clearly defined service boundaries, typed interfaces, dependency injection, transactional persistence, structured concurrency, deterministic state management, bounded resource consumption, reliable lifecycle handling, and comprehensive error recovery.
Avoid monolithic architectures, excessive abstractions, duplicated functionality, fragile dependencies, uncontrolled background processes, and unnecessary complexity.
Every architectural decision must have a defensible practical purpose.
4. Exceptional user interface
The interface must achieve an exceptionally high standard of native macOS craftsmanship, taking inspiration from the conversation-first workflows of Codex and T3 Code while maintaining an original ShadowCode identity.
Make the application feel as thoughtfully designed, fluid, organized, and refined as a first-party Mac application.
Pay extraordinary attention to:

* Beautiful native system typography.
* Text hierarchy and readability.
* Consistent spacing and precise alignment.
* Native window management.
* Elegant sidebars and inspectors.
* Beautiful conversation layouts.
* Smooth transitions and meaningful animations.
* Native context menus, toolbars, and settings.
* Appropriate system materials and Liquid Glass where supported.
* Perfectly considered light and dark appearances.
* Responsive window resizing.
* Keyboard navigation and accessibility.
* Clear loading, progress, success, and error states.

Avoid visual clutter, excessive gradients, unnecessary cards, awkward spacing, oversized controls, and complicated navigation.
Every element must have a purpose and a natural location.
Create vibrant, sharp, professionally designed agent icons and avatars for Muse, Hermes, Dot, Grok, and OpenClaw. Use approved official artwork where available and authorized; otherwise create distinctive original identities. Ensure artwork remains crisp and recognizable at every supported size.
5. Effortless agent connections
Connecting an agent must be extraordinarily simple.
For example, when I select Muse, ShadowCode should guide me through connecting Muse in plain English, one straightforward step at a time.
Automatically discover supported installed runtimes where appropriate and permitted. Provide understandable instructions, genuine connection testing, clear status indicators, helpful troubleshooting, and compatible model selection.
Do not expect ordinary users to understand networking, API architecture, configuration files, ports, command-line flags, or inference protocols.
Handle technical complexity internally wherever safely possible. Place advanced configuration behind optional advanced settings.
Never display a successful connection unless the appropriate connection test has actually succeeded.
6. Local AI infrastructure
Build a reliable shared inference service that allows compatible agents to use locally running language models.
Support appropriate model discovery, downloading, loading, unloading, model selection, quantization formats, streaming responses, cancellation, model assignments, unified memory monitoring, inference benchmarking, context management, and resource scheduling.
Prevent agents from overloading the machine through uncontrolled concurrent inference or unlimited context growth.
The system must intelligently manage resources while keeping the application responsive.
Local inference should be the preferred operating mode. External model providers may be supported as explicit optional integrations, but never silently substitute paid remote inference for local processing.
7. Multi-agent collaboration
Create a genuine collaborative environment in which agents can discuss objectives, assign responsibilities, produce shared plans, exchange artifacts, review each other's work, and report progress.
Every task must have a clear objective, owner, execution budget, completion condition, and observable status.
Prevent infinite conversations, circular delegation, duplicated actions, uncontrolled execution, unnecessary token consumption, and conflicting file modifications.
Provide centralized permissions, cancellation, pause and resume where supported, approval requests, task dependencies, execution history, and meaningful error handling.
The user must remain in control of consequential operations.
8. Persistent learning and improvement
Create a persistent engineering knowledge system within ShadowCode and its development repository.
Record verified discoveries, architectural decisions, successful approaches, failed approaches, performance benchmarks, test results, known issues, user preferences, and completed work.
Use relevant previous knowledge to inform future sessions without treating unverified agent-generated conclusions as facts.
Implement a continuous improvement cycle consisting of auditing, planning, implementing, testing, measuring, reviewing, correcting, learning, and documenting.
Each development cycle must produce measurable improvements and leave the project in a better, more understandable state.
9. Triple-verification requirement
Triple-check every meaningful implementation through three distinct verification passes.
Pass one: Technical correctness. Review the code, architecture, dependencies, concurrency, security, compilation, unit tests, and integration tests.
Pass two: Real-world reliability. Test actual agent connections, local inference, collaboration, resource consumption, interrupted operations, crashes, recovery, invalid inputs, memory pressure, offline conditions, and sustained workloads.
Pass three: Product quality. Independently review the entire interface, every interaction, workflow, text element, icon, accessibility behavior, application lifecycle, and release artifact. Perform complete regression testing and fix all identified issues.
Do not claim that anything has been tested unless the test was actually performed.
If a failure occurs, investigate the underlying cause rather than applying a superficial patch.
Never remove important tests, suppress legitimate errors, or weaken security merely to achieve a passing build.
10. Security and resilience
Implement secure credential handling through Keychain, authenticated localhost services, scoped workspace permissions, controlled subprocess execution, input validation, safe file management, prompt injection defenses, transactional storage, bounded retries, and comprehensive recovery mechanisms.
Treat external agent responses, documents, tool outputs, and retrieved content as untrusted data.
Require appropriate human approval for consequential filesystem modifications, destructive operations, external data transfers, publishing, sensitive credentials, and unrestricted command execution.
Design for failures rather than assuming everything will work correctly.
No application is literally unbreakable, but pursue the highest practical level of resilience through evidence-based engineering and extensive testing.
11. Distribution readiness
Prepare ShadowCode for eventual public open-source distribution through GitHub.
Maintain professional documentation, installation instructions, architecture diagrams, build instructions, contributor guidelines, security documentation, privacy disclosures, licensing information, changelogs, reproducible builds, original application artwork, and verified release artifacts.
Produce Apple Silicon-native builds with accurate signing and notarization status, appropriate release packaging, and SHA-256 checksums.
Do not publish, push, overwrite repositories, or permanently delete backups without authorization.
12. Begin implementation immediately
Do not spend the entire session generating another conceptual plan.
Read the PDF, examine the recovered project, establish a verified baseline, formulate a concise implementation strategy, and begin rebuilding ShadowCode in controlled, independently testable milestones.
Prioritize the foundational architecture, native application shell, genuine agent connectivity, shared local inference, secure messaging, and durable workspace functionality before expanding into advanced orchestration.
Continue iterating through implementation, testing, optimization, visual refinement, and verification. Resolve issues systematically and maintain persistent development documentation.
Ask me for input only when a genuine product decision, required credential, unavailable capability, or consequential operation requires my involvement. Otherwise, proceed independently using sound engineering judgment.
The final objective is to create an extraordinarily polished, powerful, dependable, original, open-source macOS agent harness that is a pleasure to use every day.
ShadowCode should manage enormous complexity internally while remaining beautifully simple externally.
Different agents. One workspace.
