# Preliminary invention intake

Internal review only. No determination of novelty, inventorship, patentability, ownership or freedom to operate. No prior-art search completed.

**Technical problem.** During disconnected exercises a local storage receipt can be mistaken for human review. Retrying across unrelated transport sessions may also send test data to unintended recipients.

**Observed implementation.** The orchestrator queues by mode and room. SQLite records local persistence, attempted delivery and recipient events. The relay tracks short-lived routes. A desk acknowledgement travels as a separate message linked to a matching incident. A simulator exercises partitions without claiming radio performance. See lib/communication, lib/services/message_orchestrator.dart, lib/data and test/lan_test.dart. These mechanisms may be conventional individually or in combination.

**Evidence requested.** Record each human contributor's specific conceptual contribution, relevant dates, sketches, alternatives, implementation revisions, experiments, failures, AI assistance and corroborating records. Identify funding, employment, external components and any disclosure, sale, demo or publication dates. No assumption of confidentiality or priority from Git timestamps.

**Review path.** Before external demonstration refer the record to counsel. Search published patents, standards, store-and-forward messaging, delay-tolerant networks, incident systems and public repositories. Compare proposed elements against dated references and evaluate freedom to operate separately. Determine true inventors and any signed assignments before a filing decision. See [WIPO patent FAQ](https://www.wipo.int/en/web/patents/faq_patents).
