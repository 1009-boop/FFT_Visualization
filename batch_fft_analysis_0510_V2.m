clear; clc; close all 
tic;
%% ========== 参数设置 ==========
fm = 585e6 ;   % 调制中心频率 (Hz)
data_file ="E:\新建文件夹\张浩2\测试点2_95m_585mhz_80mm_0.5w (2).dat";
% 时间窗口
time_start = 0;     % 起始时间 (s)
time_end   = 1;     % 结束时间 (s)
num_segments = 500; % 时间分段数
% 频率扫描
freq_span = 50000;       % 扫描范围：fm ± freq_span
freq_step = 100 ;        % 频率步进 (Hz)
% 是否按每个时间窗口内的光子数归一化
use_photon_normalization = true;

%% ========== 读取数据 ==========
[intime, Mar] = LYLB_TTTR(data_file);
Bin = 16; % 16 ps
ptime_in = intime(:, 2) * Bin / 1e12;   % 转换为秒

%% ========== 构建时间轴和频率轴 ==========
seg_length = (time_end - time_start) / num_segments;
time_edges = linspace(time_start, time_end, num_segments + 1);
time_centers = time_edges(1:end-1) + seg_length / 2;
freq_axis = (fm - freq_span : freq_step : fm + freq_span).';
freq_offset = freq_axis - fm;           % 相对中心频率的偏移量
num_freq = length(freq_axis);

%% ========== 预先对光子时间进行分段 ==========
disp('正在预处理光子时间分组...');
seg_indices = discretize(ptime_in, time_edges);
ptime_segs = cell(num_segments, 1);
for seg = 1:num_segments
    ptime_segs{seg} = ptime_in(seg_indices == seg);
end

%% ========== 初始化时频矩阵 ==========
spectra_matrix = nan(num_freq, num_segments);
photon_counts = zeros(num_segments, 1);

%% ========== 逐时间窗口计算频谱 ==========
disp('正在使用 nufft 并行计算频谱...');
parfor seg = 1:num_segments
    ptime_seg = ptime_segs{seg}; 
    num_photons = numel(ptime_seg);
    photon_counts(seg) = num_photons;
    
    if num_photons == 0
        spectra_matrix(:, seg) = nan; 
        continue;
    end
    
    % ========== 【核心优化：NUFFT】 ==========
    % nufft 直接处理非均匀时间标签，无需生成庞大中间矩阵
    % 第一个参数是信号幅值（这里每个光子脉冲权重为1）
    % 第二个参数是光子到达时间
    % 第三个参数是需要查询的目标频率向量
    amplitude = abs(nufft(ones(num_photons, 1), ptime_seg, freq_axis));
    
    if use_photon_normalization
        amplitude = amplitude / num_photons;
    end
    spectra_matrix(:, seg) = amplitude;
end

%% ========== 绘制时频图 ==========
figure('Color', 'w', ...
       'Name', 'Time-Frequency Spectrum', ...
       'NumberTitle', 'off', ...
       'Position', [100, 100, 1100, 650]);
imagesc(time_centers, freq_offset, spectra_matrix);
axis xy;
xlabel('Time (s)', 'FontSize', 13);
ylabel('Frequency offset from f_m (Hz)', 'FontSize', 13);
cb = colorbar;
if use_photon_normalization
    ylabel(cb, 'Normalized amplitude (a.u.)', 'FontSize', 12);
else
    ylabel(cb, 'Amplitude (a.u.)', 'FontSize', 12);
end
title('Time-frequency spectrum', 'FontSize', 14);
colormap turbo;
set(gca, 'FontSize', 12, 'LineWidth', 1.0);
grid on;

%% ========== 显示光子数 ==========
fprintf('\n各时间窗口光子数：\n');
for seg = 1:num_segments
    % 这里仅打印前5个和后5个，避免刷屏（如果需要全量打印可以修改）
    if seg <= 5 || seg > num_segments - 5
        fprintf('窗口 %03d: %.4f–%.4f s, 光子数 = %d\n', ...
            seg, time_edges(seg), time_edges(seg+1), photon_counts(seg));
    elseif seg == 6
        fprintf('......\n');
    end
end

toc;
disp('运行完成！');