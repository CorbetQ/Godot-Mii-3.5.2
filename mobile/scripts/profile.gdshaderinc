// Stage reserves layers 19 and 20 for its profile. Camera-local selection
// also works for the benchmark and for portrait baking with pooled materials.
int render_tier(uint layers) {
	return min(2, int((layers >> 18u) & 3u));
}
