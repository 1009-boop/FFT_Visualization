function result = fft_window_analysis(data_file, params)
% GPU NDFT-based windowed frequency spectrum analysis
% Uses direct complex exponential sum on GPU (no FFT binning, no Nyquist limit)
% Input:
%   data_file - path to .dat file
%   params    - struct: fm, time_start, time_end, num_segments, freq_span, freq_step
% Output:
%   result    - struct: spectra_mat, freq_vec, param_mat, elapsed_time, total_photons

t_start = tic;

[intime, ~] = LYLB_TTTR_Fast(data_file);
Bin = 16;
t_all = intime(:, 2) * Bin / 1e12;

freq_vec = (params.fm - params.freq_span) : params.freq_step : (params.fm + params.freq_span);
num_freq = length(freq_vec);

window_time = (params.time_end - params.time_start) / params.num_segments;

fprintf('--- FFT 物理参数 ---\n');
fprintf('窗口时长: %.6f s\n', window_time);
fprintf('查询频点数: %d 个\n', num_freq);
fprintf('计算模式: GPU NDFT (直接复指数求和)\n');
fprintf('--------------------\n');

t_edges = linspace(params.time_start, params.time_end, params.num_segments + 1);

spectra_mat = zeros(num_freq, params.num_segments);
param_mat = zeros(params.num_segments, 4);

for seg_idx = 1:params.num_segments
    t_seg_start = t_edges(seg_idx);
    t_seg_end = t_edges(seg_idx + 1);

    idx_seg = t_all >= t_seg_start & t_all < t_seg_end;
    t_seg = t_all(idx_seg);
    num_photons = length(t_seg);

    if num_photons == 0
        param_mat(seg_idx, :) = [t_seg_start, t_seg_end, 0, 0];
    else
        tic_gpu = tic;

        t_seg_gpu = gpuArray(t_seg);
        spectra_target_gpu = zeros(num_freq, 1, 'gpuArray');

        for k = 1:num_freq
            f_current = freq_vec(k);
            spectra_target_gpu(k) = abs(sum(exp(-1i * 2 * pi * f_current * t_seg_gpu)));
        end

        spectra_target = gather(spectra_target_gpu);
        gpu_time = toc(tic_gpu);

        spectra_mat(:, seg_idx) = spectra_target;
        param_mat(seg_idx, :) = [t_seg_start, t_seg_end, num_photons, gpu_time];

        fprintf('  窗口 %02d (光子数=%8d): GPU 运算耗时 %.4f 秒\n', ...
            seg_idx, num_photons, gpu_time);
    end
end

result.spectra_mat = spectra_mat;
result.freq_vec = freq_vec;
result.param_mat = param_mat;
result.elapsed_time = toc(t_start);
result.total_photons = sum(param_mat(:, 3));
end


function [Data, Mar] = LYLB_TTTR_Fast(str)
    fid = fopen(str, 'r');
    dat = fread(fid, [4, Inf], 'uint8=>double')';
    fclose(fid);

    if isempty(dat)
        Data = []; Mar = []; return;
    end

    if isequal(dat(1,:), [235 144 183 19])
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,3),3),8) + dat(:,4)), ...
                (bitshift(bitand(dat(:,1),1),14) + bitshift(dat(:,2),6) + bitshift(dat(:,3),-2))];
        is_overflow = (Data(:,2) == 63);
        Data(:,3) = Data(:,3) + cumsum(is_overflow) * 1024;
        id = (Data(:,1) == 1); Mar = Data(id, 2:2:4);
    else
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,1),1),24) + bitshift(dat(:,2),16) + bitshift(dat(:,3),8) + dat(:,4))];
        is_overflow = (Data(:,2) == 63);
        Data(:,3) = Data(:,3) + cumsum(is_overflow) * (bitshift(1,25) + 1);
        id = (Data(:,1) == 1); Mar = Data(id, 2:3);
        try d = (Mar(:,1) <= 4); Mar = Mar(d, 2); catch; end
    end
    id = (Data(:,1) == 0); Data = Data(id, 2:end);
end
