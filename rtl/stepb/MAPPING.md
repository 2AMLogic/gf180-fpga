# What a mapping tool must know about the three-stage tile

For `logic_tile_routed_3stage` and the 2×2 model `fabric_2x2_3stage.v`
(ADR-0007, issue #386). The tile is not adopted. These are RTL cycle facts,
shown by `../../verification/fabric_stepb/`; they say nothing about timing.

## Clocks

- **A logic block (BEL) takes 3 clocks**: input register, LUT middle register,
  output register. All four BELs of a tile are the same.
- Routing tracks and tile seams add 0 clocks. The count is per BEL on a path,
  not per tile crossed: a path through *k* BELs arrives 3*k* clocks later.
- Every BEL output is registered. The `reg_sel` bits have no effect.
- Paths that meet at a LUT must pass through the same number of BELs, or the
  LUT combines values from different input vectors. Balancing costs a buffer
  BEL, and its tracks, for each missing level.

## Enable and reset

- **A combinational-style BEL needs EN = 1, and SR = 0** unless a reset is
  intended. The switch matrix has no constant source for either select. EN of
  BEL *n* reads track *n* of one of the four edges; SR, shared by the tile,
  reads track 0 of one edge.
- So a 1 has to be driven at a fabric boundary (or by a BEL) and routed to every
  tile that uses a BEL. Forwarding keeps the track index, and these tracks are
  lost to data. A 0 can be any track driven to constant 0.
- EN, SR and LUT inputs are captured on the same edge and reach the output
  together, 3 clocks later. SR is synchronous and has priority over EN. EN
  holds only the output register; the two earlier stages sample every clock.

## Start-up

The input and middle registers have no reset. A feed-forward circuit's output
is meaningless for 3 × (its deepest BEL count) clocks. A reset reaches the
output register 3 clocks after it is sampled. In a one-BEL feedback loop a
one-clock reset initialises only one of the three interleaved phases (below);
holding it for 3 clocks initialises all of them.

## Circuits that cannot be mapped as before

- **Feedback loops.** In a loop through *n* BELs a value recurs through the
  feedback after 3*n* clocks, not after one, so the loop holds 3*n* independent
  interleaved states. This is the recurrence latency, not the output cadence:
  the output register can change on every clock as the phases alternate. Toggle
  flip-flops, counters, accumulators, LFSRs, shift-register-fed state machines
  and the blinky demo cannot be mapped unchanged. They need a netlist
  transformation that accepts the longer recurrence and initialises the interleaved
  states, or a clock-enable scheme; neither exists here. The `loop` route shows
  the one-BEL case.
- **Unbalanced reconvergence** (above), and any design whose interface expects
  an answer in the same clock or one clock later.

A feed-forward design can be mapped if it tolerates the added latency and has
room for the balancing and constant routes.

## Seam endpoints

The physical seams join same-index tracks on facing edges, for example
`(x,y).e_out[t]` to `(x+1,y).w_in[t]`. The stamped `LOGIC4.csv` instead pairs
`E1BEG` with `E1END`, so FABulous routes need their receiving endpoints
translated (see `../README.md`).

A BEL input reads only an edge track, and no track turns back on its own edge,
so feeding a BEL from a BEL of the same tile takes a route out through
neighbouring tiles and back.
