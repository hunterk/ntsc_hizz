#version 450

#pragma format R16G16B16A16_SFLOAT

layout(push_constant) uniform Push
{
	vec4 SourceSize;
	vec4 OriginalSize;
	vec4 OutputSize;
	uint FrameCount;
	float filterPicker;
} params;

#pragma parameter filterPicker "Filter Type (0 = notch, 1 = comb)" 0.0 0.0 1.0 1.0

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
   if(params.filterPicker > 0.5){
      // Horizontal texel offset
      float texel = params.SourceSize.z;

      // Sample composite signal from neighboring pixels
      float sM1 = texture(Source, vTexCoord - vec2(texel, 0.0)).r;
      float s0  = texture(Source, vTexCoord).r;
      float sP1 = texture(Source, vTexCoord + vec2(texel, 0.0)).r;

      // Notch filter to suppress 3.58 MHz
      // Using simple FIR kernel tuned for chroma suppression
      float luma = sM1 * 0.25 + s0 * 0.5 + sP1 * 0.25;

      // Chroma is the residual (subtract filtered Y from raw composite)
      float chroma = s0 - luma;

      // Pack filtered result for next pass
      FragColor = vec4(luma, chroma, 0.0, 1.0);
   }else{
      float texelX = params.SourceSize.z;
      float texelY = params.SourceSize.w;

      // Get composite signal from current line and previous line
      float curr = texture(Source, vTexCoord).r;
      float prev = texture(Source, vTexCoord - vec2(0.0, texelY)).r;

      // Comb filter
      float luma   = 0.5 * (curr + prev);  // luma stays the same across lines
      float chroma = 0.5 * (curr - prev);  // chroma alternates phase → difference isolates it

      FragColor = vec4(luma, chroma, 0.0, 1.0);
   }
}
