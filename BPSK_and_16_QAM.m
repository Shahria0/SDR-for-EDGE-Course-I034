
% Phase 1: BPSK & M-QAM Simulation over AWGN

clear; clc; close all;

% Simulation Parameters 
N_bits = 1e5;             
M_qam = 16;               
k_qam = log2(M_qam);      
EbNo_vec = 0:2:12;        

% Initialize error rate arrays
ber_bpsk_sim = zeros(size(EbNo_vec));
ber_qam_sim  = zeros(size(EbNo_vec));

% Generate Random Bitstream 
txBits_bpsk = randi([0 1], N_bits, 1);
% For QAM, ensure the number of bits is a multiple of k_qam
N_bits_qam = floor(N_bits/k_qam) * k_qam; 
txBits_qam = randi([0 1], N_bits_qam, 1);

% Modulation 
% BPSK: 0 -> 1+0j, 1 -> -1+0j
txSym_bpsk = pskmod(txBits_bpsk, 2, 'InputType', 'bit');
% M-QAM
txSym_qam  = qammod(txBits_qam, M_qam, 'InputType', 'bit', 'UnitAveragePower', true);

% Simulation Loop 
for i = 1:length(EbNo_vec)
    % Calculate Signal-to-Noise Ratio (SNR) for the channel
    % For BPSK: SNR = Eb/No. For QAM: SNR = Eb/No + 10*log10(k)
    snr_bpsk = EbNo_vec(i);
    snr_qam  = EbNo_vec(i) + 10*log10(k_qam);
    
    % Pass through AWGN Channel
    rxSym_bpsk = awgn(txSym_bpsk, snr_bpsk, 'measured');
    rxSym_qam  = awgn(txSym_qam, snr_qam, 'measured');
    
    % Demodulation (Hard Decision)
    rxBits_bpsk = pskdemod(rxSym_bpsk, 2, 'OutputType', 'bit');
    rxBits_qam  = qamdemod(rxSym_qam, M_qam, 'OutputType', 'bit', 'UnitAveragePower', true);
    
    % Calculate Experimental BER
    [~, ber_bpsk_sim(i)] = biterr(txBits_bpsk, rxBits_bpsk);
    [~, ber_qam_sim(i)]  = biterr(txBits_qam, rxBits_qam);
    
    % Plot Constellations at a specific Eb/No (e.g., 10 dB)
    if EbNo_vec(i) == 10
        figure('Name', 'Constellation Diagrams at Eb/No = 10 dB');
        subplot(1,2,1); plot(rxSym_bpsk, 'b.'); title('BPSK Received'); grid on; axis square;
        subplot(1,2,2); plot(rxSym_qam, 'r.'); title([num2str(M_qam) '-QAM Received']); grid on; axis square;
    end
end

% Theoretical BER Calculations 
ber_bpsk_th = berawgn(EbNo_vec, 'psk', 2, 'nondiff');
ber_qam_th  = berawgn(EbNo_vec, 'qam', M_qam);

% Plotting Performance Metrics 
figure('Name', 'BER Performance');
semilogy(EbNo_vec, ber_bpsk_th, 'b-', 'LineWidth', 2); hold on;
semilogy(EbNo_vec, ber_bpsk_sim, 'bo', 'MarkerSize', 8);
semilogy(EbNo_vec, ber_qam_th, 'r-', 'LineWidth', 2);
semilogy(EbNo_vec, ber_qam_sim, 'r*', 'MarkerSize', 8);
grid on;
legend('BPSK (Theoretical)', 'BPSK (Simulated)', ...
       [num2str(M_qam) '-QAM (Theoretical)'], [num2str(M_qam) '-QAM (Simulated)']);
xlabel('$$E_b/N_0$$ (dB)', 'Interpreter', 'latex');
ylabel('Bit Error Rate (BER)');
title('Simulated vs Theoretical BER for BPSK and M-QAM');