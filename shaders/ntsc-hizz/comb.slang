#version 450

layout(push_constant) uniform Push
{
	vec4 SourceSize;
	vec4 OriginalSize;
	vec4 OutputSize;
	uint FrameCount;
} params;

layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
} global;

#pragma stage vertex
layout(location = 0) in vec4 Position;
layout(location = 1) in vec2 TexCoord;
layout(location = 0) out vec2 vTexCoord;

void main()
{
   gl_Position = global.MVP * Position;
   vTexCoord = TexCoord * 1.0001;
}

#pragma stage fragment
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;

vec3 combFilter(sampler2D yiqTex, vec2 uv, vec2 texelSize) {
    vec3 colM1 = texture(yiqTex, uv - vec2(0.0, texelSize.y)).rgb;
    vec3 col0  = texture(yiqTex, uv).rgb;
    vec3 colP1 = texture(yiqTex, uv + vec2(0.0, texelSize.y)).rgb;

    float y = col0.x;

    // Chroma is out of phase between lines in NTSC.
    // This cancels the chroma component that changes line-to-line.
    bool isEvenLine = mod(params.SourceSize.y, 2.0) < 1.0;

    float i = isEvenLine ? colP1.y : colM1.y;
    float q = isEvenLine ? colP1.z : colM1.z;

    return vec3(y, i, q);
}

vec3 yiq2rgb(vec3 yiq) {
    float r = dot(yiq, vec3(1.0, 0.956, 0.621));
    float g = dot(yiq, vec3(1.0, -0.272, -0.647));
    float b = dot(yiq, vec3(1.0, -1.106, 1.703));
    return vec3(r, g, b);
}

void main()
{
    vec3 combed = combFilter(Source, vTexCoord, params.SourceSize.zw).rgb;
    FragColor = vec4(yiq2rgb(combed), 1.0);
}
