#version 450

#pragma format R16G16B16A16_SFLOAT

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

void main()
{
    // Get neighboring pixels (horizontally)
    vec3 colM1 = texture(Source, vTexCoord - vec2(params.SourceSize.z, 0.0)).rgb;
    vec3 col0  = texture(Source, vTexCoord).rgb;
    vec3 colP1 = texture(Source, vTexCoord + vec2(params.SourceSize.z, 0.0)).rgb;
    
    // Luma: unfiltered (or lightly filtered, if needed)
    float y = col0.x;
    
    // Soft low-pass on chroma
    float i = 0.25 * colM1.y + 0.5 * col0.y + 0.25 * colP1.y;
    float q = 0.25 * colM1.z + 0.5 * col0.z + 0.25 * colP1.z;

    FragColor = vec4(y,i,q, 1.0);
}
