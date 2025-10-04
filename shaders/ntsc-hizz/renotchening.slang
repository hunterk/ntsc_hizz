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
   vTexCoord = TexCoord;
}

#pragma stage fragment
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;

// Constants
const float subcarrierHz = 3.579545e6;
const float PI = 3.141592654;

void main()
{
   vec4 yiqTex = texture(Source, vTexCoord);
   vec2 texel = params.SourceSize.zw;
   float dotClockHz = yiqTex.a; // stored value
   
   float omega = 2.0 * PI * subcarrierHz / dotClockHz;
   float cosw = cos(omega);
   float norm = 1.0 + 2.0 * cosw * cosw;
   
   float prevPx = texture(Source, vTexCoord - vec2(texel.x, 0.0)).r;
   float nextPx = texture(Source, vTexCoord + vec2(texel.x, 0.0)).r;
   
   // Notch filter at 3.58
   float luma = (yiqTex.r - 2.0 * cosw * prevPx + nextPx) / norm/2.;
   
   FragColor = vec4(luma, yiqTex.g, yiqTex.b, 1.0);
}
