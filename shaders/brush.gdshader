shader_type canvas_item;
// Turns a photo into a painting. Around every point it looks at four small squares, and
// takes the average color of the calmest one. That keeps edges sharp and removes all the
// small things, just like a broad brush. It is called a Kuwahara filter.
//
// It reads the photo 64 times for every point, so it runs only once for each picture.

const int SIZE = 3;

vec3 paint(sampler2D picture, vec2 uv) {
	vec2 pixel = 1.5 / vec2(384.0, 512.0);
	vec3 best = vec3(0.0);
	float calmest = 1000.0;
	for (int q = 0; q < 4; q++) {
		vec2 way = vec2(q % 2 == 0 ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0);
		vec3 sum = vec3(0.0);
		vec3 squares = vec3(0.0);
		for (int x = 0; x <= SIZE; x++) {
			for (int y = 0; y <= SIZE; y++) {
				vec3 c = textureLod(picture, uv + vec2(float(x), float(y)) * way * pixel, 0.0).rgb;
				sum += c;
				squares += c * c;
			}
		}
		float count = float((SIZE + 1) * (SIZE + 1));
		sum /= count;
		vec3 spread = abs(squares / count - sum * sum);
		float unrest = spread.r + spread.g + spread.b;
		if (unrest < calmest) {
			calmest = unrest;
			best = sum;
		}
	}
	return best;
}

void fragment() {
	COLOR = vec4(paint(TEXTURE, UV), 1.0);
}
