---
title: A roofline for hierarchical satellite networks
date: '2026-12-18T13:17:28Z'
description: If I can serve six requests per transmission instead of two, can I serve more users? Watch where
  the multicast and XOR dots sit as you increase the relay rate from 18 to 30 packets/s.
---

If I can serve six requests per transmission instead of two, can I
serve more users? Watch where the multicast and XOR dots sit as you
increase the relay rate from 18 to 30 packets/s.

{{< roofline >}}

## Watch the bend pass the multicast point

In this example each user needs one packet per second. The two LEO satellites can make
24 transmissions per second between them. One transmission serves one
request with unicast, two with multicast and six with a coded broadcast
(XOR). Those are the three dots. The packets reach the satellites through
a relay in medium Earth orbit (MEO). The rates are illustrative.

**Start at 18 packets/s.** The relay can supply 36 users.
Moving from unicast to multicast gets us from 24 to 36. Moving farther
right to XOR leaves us at 36. The two schemes use 18 and 6 downlink
transmissions per second, respectively. We save 12 transmissions every
second, but the relay still has to feed every new user.

**Raise the relay rate to 24.** The bend lands exactly on
multicast. Both schemes now serve 48 users. This is the last point at
which coding on the downlink buys us no extra users.

**Now try 30.** The bend passes multicast. Its dot stays at
48 while XOR rises to 60. If I need to serve 60 users, I now know that
neither a faster relay alone nor a better downlink code alone will get me
there. With the encoder at LEO, I need both.

## How I drew the curve

In October 2025, I drew three boxes in my notebook and wrote
“Caching over the sky” above them. I was borrowing an idea from the
[Roofline model](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2008/EECS-2008-134.html).
In a computer, I would ask how much computation I get out of a byte moved
from memory. Here I ask how many user requests I can satisfy per packet
transmitted at each layer. I’ll call this *reuse*, γ.

Imagine twelve people downloading map tiles. Six are under each LEO
satellite. In each group, two need A, two need B and two need C.
Everyone already has the other two tiles. A satellite in geostationary
orbit (GEO) sends the three tiles once to MEO. The relay keeps a copy
and forwards the tiles separately to each LEO. The same twelve requests
therefore give us different reuse factors along the route.

<table class="roof-counts">
  <caption>Transmissions for twelve requests, with coding at LEO</caption>
  <thead><tr><th scope="col">Link</th><th scope="col">Packets</th><th scope="col">Reuse</th></tr></thead>
  <tbody>
    <tr><th scope="row">GEO to MEO</th><td>3</td><td>4</td></tr>
    <tr><th scope="row">MEO to both LEOs</th><td>6</td><td>2</td></tr>
    <tr><th scope="row">LEOs to users</th><td>2</td><td>6</td></tr>
  </tbody>
</table>

On the last hop, each LEO can send six individual packets, broadcast
the three tiles separately, or broadcast **A ⊕ B ⊕ C** once.
The user missing A recovers it by XORing the broadcast with B and C.
The same pattern arises when different terminals miss different packets
in an earlier broadcast, as in the
[satellite multicast repair example in RFC 8975](https://www.rfc-editor.org/rfc/rfc8975.html#section-3.2).

**The slope.** At γ<sub>L</sub> requests per downlink
transmission, the two LEOs can serve at most 24γ<sub>L</sub> users.
That gives the diagonal.

**The height.** GEO sends up to 15 packets/s at a reuse of
four, enough for 60 users. MEO sends up to <var>r<sub>M</sub></var>
packets/s at a reuse of two. Each LEO has room for 36 sessions.
The lowest of these three ceilings sets the height of the flat part.

$$
H = \min\{60, 2r_M, 72\}.
$$

**The bend.** The two lines meet when 24γ<sub>L</sub> = H.
Dividing the height by the slope tells us how much reuse is enough.

$$
\gamma^* = H / 24.
$$

We can also **read the curve backwards**. Draw a horizontal
line at 60 users. To reach that height, the relay needs at least 60 / 2 = 30
packets/s. The diagonal meets the line at 60 / 24 = 2.5 requests per
transmission. That gives me a design target before I have even chosen
a code. Multicast falls short. XOR clears it.

The curve is an upper bound. The dots are specific reuse values we can
realize here. There is no guarantee that a scheme exists at every point
along the curve.

<details>
  <summary>Deriving the bound for any number of layers</summary>
  <p>Take one batch of <var>D</var> fulfilled requests for equal-sized
  packets. Let <var>T<sub>i</sub></var> count packets transmitted at layer
  <var>i</var>, including retransmissions. Count a broadcast once, and
  count each request once when the receiver can reconstruct its packet.
  Write γ<sub>i</sub> = D / T<sub>i</sub>. Omit layers carrying no traffic.</p>

  <p>With <var>N</var> users each requesting <var>λ</var> packets per
  second, we need <var>Nλ / D</var> batches per second at the same demand
  mix. A layer with a budget of <var>r<sub>i</sub></var> packets per
  second must satisfy</p>
  <p class="roof-eq">(Nλ / D) T<sub>i</sub> ≤ r<sub>i</sub>.</p>
  <p>With <var>S</var> available sessions, the network ceiling is</p>
  <p class="roof-eq">N ≤ min { S, min<sub>i</sub> (r<sub>i</sub>γ<sub>i</sub> / λ) }.</p>
  <p>To plot any one layer, hold the other loads fixed. Its slope is
  <var>r<sub>i</sub> / λ</var>. The smallest remaining limit sets the
  height. All the loads must come from a single feasible scheme. For
  variable packet sizes use bits throughout, or account for airtime if
  different receivers require different transmission rates.</p>
</details>

## Can I raise the roof without buying a faster link?

Go back to 18 packets/s. Both LEOs broadcast exactly the same XOR.
Why send all three tiles to each satellite? If MEO forms the XOR, it
only has to send two copies. If GEO forms it, the first link also carries
just one packet. In each case the last hop still serves six requests
per transmission.

<table class="roof-counts" id="encoder-comparison">
  <caption>Same downlink code, same link rates, different ceilings</caption>
  <thead><tr><th scope="col">Encoder</th><th scope="col">Packets<br />G, M, L</th><th scope="col">Limit</th><th scope="col">Users</th></tr></thead>
  <tbody>
    <tr><th scope="row">LEO</th><td>3, 6, 2</td><td>MEO</td><td>36</td></tr>
    <tr><th scope="row">MEO</th><td>3, 2, 2</td><td>GEO</td><td>60</td></tr>
    <tr><th scope="row">GEO</th><td>1, 2, 2</td><td>Sessions</td><td>72</td></tr>
  </tbody>
</table>

For a target of 60 users, **moving the encoder just one hop
upstream is enough**. Five batches per second cost GEO 15 packets,
MEO 10 and each LEO five. Moving the encoder all the way to GEO allows
six batches per second. The satellites then run out of sessions.

This is the distinction I wanted the roofline to make visible.
Improving the last-hop code moves a point along the curve.
Changing what travels upstream changes the curve itself. At the same
reuse of six on the downlink, the ceiling rises from 36 to 60 to 72 users.

## How far can I trust this picture?

I counted delivery only. Each batch uses fresh tiles with the same
side information pattern. If the network had to fill the caches first,
I would charge those transmissions to the requests they benefit.
The schedules also assume balanced loads, reliable links operating in
parallel and enough time to pipeline batches. Short contact windows
can make the bound optimistic.

One convenient feature of this example is that everyone lacks exactly
one of three known tiles. The same XOR works without asking who missed
which tile. If some users missed two, that shortcut breaks. How far
upstream would I still want to encode if I had to collect reception
reports before the next satellite pass?

<p class="section-intro">For the coding ideas behind the example, see
<a href="https://arxiv.org/abs/1209.5807">Fundamental Limits of Caching</a>
and <a href="https://arxiv.org/abs/1403.7007">Hierarchical Coded Caching</a>.</p>
