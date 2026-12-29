#ifndef ALV_BUNDLE
#define ALV_BUNDLE

/*
    What grows goes through two more stages than a stone does, and every number that is handed from one to the next costs time for each of a million triangles, blades or not. (With a slot of
    its own for everything the plants took twice as long as their blades did.) So it travels in bundles: colours in eight bits a channel, as the game has them, directions in ten, light in
    sixteen, and how far the wind has moved a leaf since the last frame in ten bits of the largest such move of the triangle.
*/

uint packDir(vec3 v) { uvec3 q = uvec3(clamp(v, vec3(-1.0), vec3(1.0)) * 511.0 + 511.5); return q.x | q.y << 10 | q.z << 20; }
vec3 unpackDir(uint p) { return (vec3(uvec3(p, p >> 10, p >> 20) & 1023u) - 511.0) / 511.0; }

#endif // ALV_BUNDLE
