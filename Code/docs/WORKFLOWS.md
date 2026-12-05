# Medical Workflow Diagrams

## Patient Care Cycle
```mermaid
flowchart TD
    A["Patient Registration"] --> B["Doctor Assignment"]
    B --> C["Dialysis Session File"]
    C --> D["Dialysis Prescription"]
    C --> E["Lab Request"]
    E --> F["Sample Collection"]
    F --> G["Lab Result Entry"]
    G --> H["Doctor Review"]
    H --> I["Treatment Update"]
    I --> C
    H --> J["Outcome Decision"]
```

## Lab Workflow
```mermaid
flowchart LR
    A["Doctor Request"] --> B["Sample Collection"]
    B --> C["Lab Pending"]
    C --> D["Processing"]
    D --> E["Result Entry"]
    E --> F["Doctor Review"]
    F --> G["Result Approval"]
```

## Patient Final Outcome
```mermaid
flowchart TD
    A["Status Change Decision"] --> B["Record Reason and Doctor"]
    B --> C{"Final State?"}
    C -- "No" --> D["Continue Treatment"]
    C -- "Yes" --> E["Cancel Future Sessions"]
    E --> F["Archive File"]
    F --> G["Administrative Report"]
```
