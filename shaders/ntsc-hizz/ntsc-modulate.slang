#version 450

#pragma format R32G32B32A32_SFLOAT

layout(push_constant) uniform Push
{
	vec4 SourceSize;
	vec4 OriginalSize;
	vec4 OutputSize;
	uint FrameCount;
	float pixelClock, rotatePhase, dummy1, exactClock, offset, chromaMod;
} params;

layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
} global;

#pragma parameter pixelClock "Pixel Clock Index (0 = Use Manual)" 4.0 0.0 27.0 1.0
#pragma parameter dummy1 "    (S/NES=4, MD=14, N64=9, GCN=25, Atari 2600=2)" 0.0000001 0.0 0.0000001 0.0000001
// These rates (in MHz) come from https://pineight.com/mw/page/Dot_clock_rates.xhtml
float dotClock[27] = float[](
   1.02, 3.58, 5.00, 5.37, 5.59, 6.00, 6.04,
   6.05, 6.09, 6.14, 6.25, 6.25, 6.29, 6.71,
   6.75, 7.00, 7.16, 7.67, 8.00, 8.19, 8.60,
   10.74, 12.27, 13.42, 13.50, 14.32, 16.36);

#pragma parameter exactClock "Manual Pixel Clock" 5.37 1.02 16.36 0.01

#pragma parameter rotatePhase "Rotate Phase per Scanline?" 1.0 0.0 1.0 1.0
bool rotPhase = bool(params.rotatePhase);

#pragma parameter offset "Phase Offset?" 1.0 0.0 1.0 1.0
bool phaseOffset = bool(params.offset);

#pragma parameter chromaMod "Chroma Mod Wave (0 = square, 1 = sine)" 0.0 0.0 1.0 1.0
bool isSine = bool(params.chromaMod);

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

const float scanlineDuration = 63.555e-6;
const float THETA = 6.28318530718;
const float PI = 3.141592654;
const float SUBCARRIER_FREQ = 3.579545e6;

void main()
{
   // divide width by two for some reason
   vec2 fragCoord = (vTexCoord.xy * params.SourceSize.xy);// / vec2(2.0, 1.0);
   
   // consult the matrix to retrieve the desired dot clock in MHz
   float dotClockHz = (params.pixelClock < 0.5) ? params.exactClock * 1.0e6 :
      dotClock[int(params.pixelClock - 1.0)] * 1.0e6;
   
   // Time (in seconds) for current pixel
   float pixelIndex = fragCoord.x + fragCoord.y * params.SourceSize.x;
   float totalPixels = params.SourceSize.x * params.SourceSize.y;
   
   // Even if we pick the correct pixel clock, our image input might be cropped
   // so we need to calculate how many dots are actually in a given pixel
   float dotsPerLine = dotClockHz * scanlineDuration;
   float dotsPerPixel = dotsPerLine / params.SourceSize.x;
   
   // TODO/FIXME: I think this part is related to losing chroma / jailbars
   // 'time' is the full-frame time, but apparently we need per-scanline sync
   //float time = ((float(params.FrameCount) * totalPixels) + pixelIndex * dotsPerPixel) / dotClockHz;
   // 'pixelClockTime' is synced per scanline
   // We have to divide width by 2 if we use this for some reason
//    float pixelClockTime = (fragCoord.x * dotsPerPixel) / dotClockHz;
   float pixelClockTime = (fragCoord.x) / dotClockHz;
   
   // Optionally add fixed phase offset per scanline (simulate burst phase shift if needed)
   float scanlineOffset = (phaseOffset) ? vTexCoord.y * params.SourceSize.y *
      scanlineDuration * SUBCARRIER_FREQ * 2.0 * PI : 0.0;
   
   // Optionally rotate phase 180 degrees on each frame
   float fieldPhase = (rotPhase) ? mod(float(params.FrameCount), 2.0) *
      PI : 0.0;

   // Subcarrier phase
//   float phase = mod(THETA * SUBCARRIER_FREQ * time, THETA);
   float phase = mod(THETA * SUBCARRIER_FREQ * pixelClockTime + fieldPhase +
      scanlineOffset, THETA);

   vec3 c0 = texture(Source, vTexCoord).rgb;
   
   float luma = c0.r;
   float I = c0.g;
   float Q = c0.b;

   // Swap between sine or square wave for chroma modulation
   float chroma = (isSine) ? I * cos(phase) + Q * sin(phase) :
      sign(cos(phase)) * I + sign(sin(phase)) * Q;
      
   // Put chroma and luma into the same wire
   float composite = luma + chroma;
   
   // store subcarrier phase in the alpha channel for later
   // we don't *need* to store chroma, but we'll use it to skip filtering to debug
   FragColor = vec4(composite, chroma, dotClockHz, phase);
   
   // DEBUG: uncomment to visualize phase
//   float phaseNorm = phase / THETA;
//   FragColor = vec4(vec3(phaseNorm), 1.0);
}
