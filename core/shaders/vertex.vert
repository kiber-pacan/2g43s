#version 460

#extension GL_EXT_buffer_reference2 : require
#extension GL_EXT_scalar_block_layout : enable

// STRUCTS

struct ModelBufferObject{
    mat4 model;
};

struct VisibleInstancesBufferObject {
    uint index;
};

struct TextureIndexBufferObject {
    uint firstIndex;
    uint indexCount;
    uint globalVertexOffset;
    uint pad2;
};

struct TextureIndexOffsetBufferObject {
    uint indexOffset;
};


// LAYOUTS

// Just UBO
layout(scalar, buffer_reference) readonly buffer UniformBufferObject {
    mat4 view; // Camera view
    mat4 projection; // Camera projection
    uint modelCount;
};


// Matrices of all the instances in engine
layout(scalar, buffer_reference) readonly buffer ModelBuffer{
    ModelBufferObject objects[];
};


// Indices of visible instances
layout(scalar, buffer_reference) readonly buffer VisibleInstancesBuffer {
    VisibleInstancesBufferObject objects[];
};


// Buffer for getting proper texture for instances
layout(scalar, buffer_reference) readonly buffer TextureIndexBuffer {
    TextureIndexBufferObject objects[];
};


layout(scalar, buffer_reference) readonly buffer TextureIndexOffsetBuffer {
    TextureIndexOffsetBufferObject objects[];
};

layout(push_constant) uniform Push {
    UniformBufferObject uniformBufferObject;
    ModelBuffer modelBuffer;
    VisibleInstancesBuffer visibleInstancesBuffer;
    TextureIndexBuffer textureIndexBuffer;
    TextureIndexOffsetBuffer textureIndexOffsetBuffer;
} constants;


layout(location = 0) in vec3 inPosition;
layout(location = 1) in vec3 inColor;
layout(location = 2) in vec2 inTexCoord;


layout(location = 0) out vec3 fragColor;
layout(location = 1) out vec2 fragTexCoord;
layout(location = 2) out flat uint textureIndex;

void main() {
    uint modelIndex = gl_DrawID;
    uint modelInstanceIndex = gl_InstanceIndex;

	// Getting index of current visible instance
	// count = 2 (2 out of 5 is visible)
	// vib = [0, 4]
	// vib[0] = 0
	// vib[1] = 4
	// Visible instances is under indices 0 and 4
    uint visibleInstanceIndex = constants.visibleInstancesBuffer.objects[modelInstanceIndex].index;
	// Also should be noted that when using vkCmdDrawIndexedIndirect instead of
	// vkCmdDrawIndexedIndirectCount we essentialy just loop through endless
	// invisible objects and discard them, instead of doing proper skipping.

	
	// Getting position of current vertex.
	gl_Position = constants.uniformBufferObject.projection * constants.uniformBufferObject.view * constants.modelBuffer.objects[visibleInstanceIndex].model * vec4(inPosition, 1.0);
	// So, from there main part of vertex buffer is done.

    // Texture indexing
    // one mesh - one index
	
	// First index   | 0  | 4  | 5  |
	// Tex count     | 4  | 1  | 2  |
	// Global offset | 0  | 40 | 60 |
	
	// ID         0      1          2          3            4          5     6 
	//          |----|--------|------------|--------|----------------|----|------|
	// Indices    5      10         15         10           20         5     8

	fragColor = inColor; // color
    fragTexCoord = inTexCoord; // uv

    uint firstIndex = constants.textureIndexBuffer.objects[modelIndex].firstIndex;
    uint rawIndex = 0;

    uint textureCount = constants.textureIndexBuffer.objects[modelIndex].indexCount;
	
	uint globalOffset = constants.textureIndexBuffer.objects[modelIndex].globalVertexOffset;
		
	// Basically add to raw index until we can't add any more
	for(uint i = 0; i < textureCount; i++) {
		uint indexOffset = constants.textureIndexOffsetBuffer.objects[firstIndex + i].indexOffset;
		if (gl_VertexIndex > globalOffset + indexOffset) {
            rawIndex++;
        }
    }
	
    // This probably gonna get me brutally mauled one day
	// Degenerate hack because texture with index 0 is missingno.ktx2
	if (rawIndex == 0) rawIndex = 1;

    textureIndex = firstIndex + rawIndex;
	// Texture indexing START
}
