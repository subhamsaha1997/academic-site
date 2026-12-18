---
title: How far does a reflection point move?
date: '2026-12-18T12:55:35Z'
description: If I move my phone a centimetre along a wall, how far does the point where a radio wave bounces
  off the wall move?
---

If I move my phone a centimetre along a wall, how far does the point where a radio wave bounces off the wall move?

Imagine looking down at a room. Put a transmitter and a receiver a metre
from the same flat wall, a few metres apart. For a single specular reflection,
the incoming and outgoing angles are equal. The wave has to bounce halfway
between the two devices, measured along the wall.

Now slide the receiver a centimetre parallel to the wall. The midpoint
moves by just **half a centimetre**. We already knew the old
path. All we needed was a small correction.

## What if one device is closer?

Let the transmitter be <var>a</var> metres from the wall and the receiver
<var>b</var> metres from it. Imagine a mirror image of the transmitter on the
other side of the wall. Draw a straight line from that image to the receiver.
Where it crosses the wall is the reflection point.

By similar triangles, that crossing is a fraction
<var>a</var> / (<var>a</var> + <var>b</var>) of the way along the line.
So if the receiver moves parallel to the wall by 1 cm, the reflection point
moves by that same fraction of a centimetre. Put the receiver right up
against the wall and the reflection point follows almost its entire motion.

## Where the shortcut breaks

Try the same experiment near the edge of a wall. A tiny movement can put
the predicted reflection point beyond the edge. The equation still gives
an answer, but the wall is no longer there.

This is the intuition behind part of my
[master’s thesis](../files/masters-thesis.pdf) on digital radio
twins. When a propagation path persists, we can use its previous geometry
to predict how it changes. Figuring out which paths persist is a different
question.
