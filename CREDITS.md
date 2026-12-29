# Credits

Alvorada was written from scratch, its textures included. This is what it owes to others.

## Code

The small random-number functions `hash11`, `hash12`, `hash13`, `hash22` and `hash33` are
["Hash without Sine"](https://www.shadertoy.com/view/4djSRW) by David Hoskins, under the MIT License:

> Copyright (c) 2014 David Hoskins.
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
> documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
> rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
> persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
> Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
> WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
> OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Published methods

- Sky: S. Hillaire, *A Scalable and Production Ready Sky and Atmosphere Rendering Technique* (2020);
  E. Bruneton and F. Neyret, *Precomputed Atmospheric Scattering* (2008)
- Clouds: M. Wrenninge et al., *Oz: The Great and Volumetric* (2013), for light that is scattered many times
- Waves: J. Tessendorf, *Simulating Ocean Water* (2001)
- Ambient occlusion: J. Jimenez et al., *Practical Realtime Strategies for Accurate Indirect Occlusion* (2016)

## Depther (AI relief, experimental)

The network that makes the relief was trained on materials released under CC0 ([ambientCG](https://ambientcg.com) and
[Poly Haven](https://polyhaven.com)), on blocks drawn by our own code, and on block textures of resource packs with open licences:
Chunilla by Chunbae, Embrace Pixels by Mwti (CC BY 4.0), Vanilla Ultra by MrUltra and LivelyPBR:Classic by Lively-Studio, with colour
palettes from LynxArt, XsRealism and Compbuild (CC BY 4.0). Some training inputs are Mojang's textures. None of these pictures is part
of the pack. Details: [the model card](https://huggingface.co/DedeProGames/Depther).
