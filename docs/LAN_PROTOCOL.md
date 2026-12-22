# LAN protocol notes

## Ports

- UDP broadcast discovery: `28741`.
- ENet host/client input transport: `28742`.
- Maximum remote peers: `1`.

## Discovery beacon

Host broadcasts the UTF-8 message:

```text
SHADOWDUEL/1|<room-name>|28742
```

The joiner reads the sender IPv4 address from `PacketPeerUDP.get_packet_ip()`. Beacons are sent once per second and expire from the lobby list after four seconds. Discovery is optional; manual host IP entry uses the same ENet connection path.

## Input packet (6 bytes)

| Offset | Type | Meaning |
|---:|---|---|
| 0 | `u32` LE | target simulation tick |
| 4 | `u16` LE | input bitmask |

Bit values:

| Bit | Action |
|---:|---|
| 0 | left |
| 1 | right |
| 2 | jump |
| 3 | light |
| 4 | heavy |
| 5 | block |
| 6 | dash |
| 7 | special |
| 8 | down / crouch |

The bitmask is composable: multiple bits may be set in the same input sample. The host and client transmit the same combined mask in the existing `u16` field. For example, `RIGHT | JUMP | HEAVY` is a forward jumping heavy strike, while `LIGHT | HEAVY` triggers the combo strike. No packet size or protocol version change is required.

## Authoritative frame packet (12 bytes)

| Offset | Type | Meaning |
|---:|---|---|
| 0 | `u32` LE | simulation tick |
| 4 | `u16` LE | Player 1 input |
| 6 | `u16` LE | Player 2 input |
| 8 | `u32` LE | host state checksum after this step |

The host is the simulation authority. It advances only after both input masks for the requested tick are present. The client advances from the host's authoritative input pair. Both endpoints calculate the same checksum after every frame. A mismatch raises the debug desync indicator; snapshot repair is not implemented in this prototype.

## Reliability and timing

Input and authoritative-frame RPCs use reliable ENet delivery. Input is scheduled three simulation ticks ahead. This is a small input-delay lockstep model, not rollback: it can stall when a remote input has not arrived and is not intended for WAN play. `network_ping` / `network_pong` uses unreliable RPCs solely to measure round-trip time.
