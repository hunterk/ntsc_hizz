#version 450

#pragma format R16G16B16A16_SFLOAT

layout(push_constant) uniform Push
{
	vec4 SourceSize;
	vec4 OriginalSize;
	vec4 OutputSize;
	uint FrameCount;
	float chromaBoost;
} params;

#pragma parameter chromaBoost "Chroma Boost" 1.0 0.01 2.0 0.01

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
layout(set = 0, binding = 3) uniform sampler2D modPass;

void main()
{
   vec2 fragCoord = (vTexCoord.xy * params.OutputSize.xy);
   vec4 filtered = texture(Source, vTexCoord);
   float luma = filtered.r;
   float chroma = filtered.g;
   float dotClockHz = filtered.b; // stored value

   float phase = filtered.a; // from earlier, stored in the alpha channel

   // Demodulate I and Q using reference subcarrier
   float I = chroma * cos(phase);
   float Q = chroma * sin(phase);
   
   I *= params.chromaBoost;
   Q *= params.chromaBoost;

   // recreate YIQ
   vec3 yiq = vec3(luma, I, Q);
   FragColor = vec4(yiq, dotClockHz);
   
   // DEBUG: uncomment to visualize chroma
//   float chromaStrength = length(vec2(I, Q));
//   FragColor = vec4(vec3(chromaStrength), 1.0);
}
