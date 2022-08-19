```mermaid
flowchart TD
    classDef external fill:#eee,stroke:#333,stroke-width:4px,color:black;
    classDef bluealsa fill:#bbf,stroke:#333,stroke-width:4px,color:black;

    A[Bluetooth Adapter] <--> B((bluetoothd daemon))
    A <---> C((bluealsa daemon))
    B <--> C
    C <--> D((bluealsa-aplay))
    C <--> E(("ALSA clients
(via plugin)"))
    C <--> F((D-Bus clients))

    class A,B external;
    class C,D,E,F bluealsa;
```