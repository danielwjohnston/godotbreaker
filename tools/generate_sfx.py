import math
import wave
import struct

def generate_tone(filename, frequency, duration, volume=0.5, wave_type='square'):
    sample_rate = 44100
    num_samples = int(sample_rate * duration)
    
    with wave.open(filename, 'w') as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(sample_rate)
        
        for i in range(num_samples):
            t = float(i) / sample_rate
            if wave_type == 'square':
                value = 1.0 if math.sin(2.0 * math.pi * frequency * t) > 0 else -1.0
            elif wave_type == 'sine':
                value = math.sin(2.0 * math.pi * frequency * t)
            elif wave_type == 'noise':
                import random
                value = random.uniform(-1.0, 1.0)
                
            # Envelope (fade out)
            envelope = max(0, 1.0 - (t / duration))
            
            sample = int(value * envelope * volume * 32767.0)
            wav_file.writeframes(struct.pack('h', sample))

import os
os.makedirs('/Users/dwjohnston/Projects/dx-ball-godot/audio', exist_ok=True)
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/paddle_hit.wav', 440, 0.1, wave_type='square')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/wall_hit.wav', 220, 0.1, wave_type='square')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/brick_hit.wav', 660, 0.1, wave_type='square')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/brick_destroy.wav', 880, 0.15, wave_type='square')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/powerup_spawn.wav', 1200, 0.3, wave_type='sine')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/powerup_collect.wav', 1500, 0.2, wave_type='sine')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/life_lost.wav', 150, 0.5, wave_type='square')
generate_tone('/Users/dwjohnston/Projects/dx-ball-godot/audio/explosion.wav', 100, 0.4, wave_type='noise')
