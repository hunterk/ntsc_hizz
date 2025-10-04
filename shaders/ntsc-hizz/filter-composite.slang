#version 450

#pragma format R16G16B16A16_SFLOAT

layout(push_constant) uniform Push
{
	vec4 SourceSize;
	vec4 OriginalSize;
	vec4 OutputSize;
	uint FrameCount;
	float filterPicker, combLines;
} params;

#pragma parameter filterPicker "Filter Type (0 = notch, 1 = comb)" 0.0 0.0 1.0 1.0

#pragma parameter combLines "Comb Filter Lines" 2.0 2.0 3.0 1.0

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
   vec4 composite = texture(Source, vTexCoord);
   float dotClockHz = composite.b;
   float phase = composite.a;
   if(params.filterPicker < 0.5){
      // Horizontal texel offset
      float texel = params.SourceSize.z;

      // Sample composite signal from neighboring pixels
      float sM1 = texture(Source, vTexCoord - vec2(texel, 0.0)).r;
      float sP1 = texture(Source, vTexCoord + vec2(texel, 0.0)).r;

      // Notch filter to suppress 3.58 MHz
      // Using simple FIR kernel tuned for chroma suppression
      float luma = (sM1 + 2.0 * composite.r + sP1) / 4.0;//sM1 * 0.25 + s0 * 0.5 + sP1 * 0.25;

      // Chroma is the residual (subtract filtered Y from raw composite)
      float chroma = composite.r - luma;

      // Pack filtered result for next pass
      FragColor = vec4(luma, chroma, 0.0, phase);
   }else{
      float texelX = params.SourceSize.z;
      float texelY = params.SourceSize.w;

      // Get composite signal from current line and previous line
      float curr = composite.r;
      float prev = texture(Source, vTexCoord - vec2(0.0, texelY)).r;
      float next = texture(Source, vTexCoord + vec2(0.0, texelY)).r;

      // Comb filter
      float luma   = (params.combLines > 2.5) ? 0.25 * prev + 0.5 * curr + 0.25 * next : 0.5 * (curr + prev);  // luma stays the same across lines
      float chroma = (params.combLines > 2.5) ? curr - 0.5 * (prev + next) : 0.5 * (curr - prev);  // chroma alternates phase -> difference isolates it

      FragColor = vec4(luma, chroma, 0.0, phase);
   }
   FragColor.b = dotClockHz;
}
