
% Phase 2: SDR Hardware Link (PlutoSDR) - BPSK Transceiver

clear; clc;

% --- SDR Parameters ---
centerFreq = 2.4e9;       
sampleRate = 1e6;        
samplesPerSymbol = 4;   
frameSize = 100;          

% --- 1. SDR Configuration ---
% PlutoSDR Transmitter
txSDR = sdrtx('Pluto', ...
    'CenterFrequency', centerFreq, ...
    'BasebandSampleRate', sampleRate, ...
    'Gain', 0); % 0 dB attenuation

% PlutoSDR Receiver
rxSDR = sdrrx('Pluto', ...
    'CenterFrequency', centerFreq, ...
    'BasebandSampleRate', sampleRate, ...
    'SamplesPerFrame', 5000, ... 
    'GainSource', 'AGC Fast Attack'); 

% 2. Pulse Shaping (RRC Filters) 
% Mitigates Inter-Symbol Interference (ISI) by limiting bandwidth
rrcTx = comm.RaisedCosineTransmitFilter(...
    'RolloffFactor', 0.5, ...
    'FilterSpanInSymbols', 8, ...
    'OutputSamplesPerSymbol', samplesPerSymbol);

rrcRx = comm.RaisedCosineReceiveFilter(...
    'RolloffFactor', 0.5, ...
    'FilterSpanInSymbols', 8, ...
    'InputSamplesPerSymbol', samplesPerSymbol, ...
    'DecimationFactor', samplesPerSymbol);

% --- 3. Framing & Synchronization Objects ---
% Barker sequence acts as a "fingerprint" for packet detection
barker = comm.BarkerCode('Length', 13, 'SamplesPerFrame', 13);
preambleBits = (barker() + 1) / 2; % Convert -1/1 to 0/1 bits
preambleSym = pskmod(preambleBits, 2, 'InputType', 'bit');

% Carrier Synchronizer 
carrierSync = comm.CarrierSynchronizer(...
    'Modulation', 'BPSK', ...
    'SamplesPerSymbol', 1, ...
    'DampingFactor', 0.707, ...
    'NormalizedLoopBandwidth', 0.01);

% Preamble Detector (Cross-correlates to find start of data)
preambleDetector = comm.PreambleDetector(preambleSym, 'Threshold', 10);

% 4. Transmission Data 
dummyMessage = "Hello SDR World! This is a test message. ";
msgChars = char(dummyMessage);
% Pad message to maintain a constant frame size
if length(msgChars) < frameSize
    msgChars = [msgChars, repmat(' ', 1, frameSize - length(msgChars))];
end

% Convert characters to bits 
msgBits = reshape(dec2bin(msgChars, 8).'-'0', [], 1);
dataSym = pskmod(msgBits, 2, 'InputType', 'bit');

% Assemble Frame: [Preamble | Data]
frameSym = [preambleSym; dataSym];

% Apply Pulse Shaping
txSignal = rrcTx(frameSym);

% Transmit continuously in a loop 
disp('Starting continuous transmission...');
transmitRepeat(txSDR, txSignal); 
% Loads waveform into SDR hardware buffer

% 5. Continuous Receive & Processing Loop 
disp('Starting receiver loop. Press Ctrl+C to stop.');
rxFramesToProcess = 20; % Run loop 20 times for demonstration

for i = 1:rxFramesToProcess
    % 1. Receive over-the-air signal
    rxSignal = rxSDR();
    
    % 2. Receive Filtering (Matched Filter) & Downsampling
    rxFiltered = rrcRx(rxSignal);
    
    % 3. Carrier Frequency & Phase Offset Correction
    % Unspins the constellation to lock onto the BPSK phase
    rxSync = carrierSync(rxFiltered);
    
    % 4. Frame Synchronization
    % Search for the Barker preamble
    [idx, detMetric] = preambleDetector(rxSync);
    
    if ~isempty(idx) && idx(1) > length(preambleSym)
        % Ensure we have enough data after the preamble to extract a full frame
        startIdx = idx(1);
        payloadLength = length(dataSym);
        
        if (startIdx + payloadLength - 1) <= length(rxSync)
            % Extract the payload symbols
            extractedData = rxSync(startIdx : startIdx + payloadLength - 1);
            
            % 5. Demodulation
            rxBits = pskdemod(extractedData, 2, 'OutputType', 'bit');
            
            % 6. Convert Bits back to Characters
            try
                rxChars = char(bin2dec(reshape(char(rxBits + '0'), 8, []).'));
                fprintf('Rx Frame %d: %s\n', i, strtrim(rxChars'));
            catch
                fprintf('Rx Frame %d: [Corrupted Data]\n', i);
            end
        else
            fprintf('Rx Frame %d: Preamble found, but payload truncated.\n', i);
        end
    else
        fprintf('Rx Frame %d: No preamble detected.\n', i);
    end
end

% Cleanup
release(txSDR);
release(rxSDR);
disp('SDR Released.');