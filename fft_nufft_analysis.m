function result = fft_nufft_analysis(data_file, params)
% NUFFT-based time-frequency spectrum analysis
% Input:
%   data_file - path to .dat file
%   params    - struct: fm, time_start, time_end, num_segments, freq_span, freq_step, use_photon_normalization
% Output:
%   result    - struct: spectra_matrix, time_centers, freq_offset, photon_counts, elapsed_time, total_photons

t_start = tic;

[intime, ~] = LYLB_TTTR(data_file);
Bin = 16;
ptime_in = intime(:, 2) * Bin / 1e12;

seg_length = (params.time_end - params.time_start) / params.num_segments;
time_edges = linspace(params.time_start, params.time_end, params.num_segments + 1);
time_centers = time_edges(1:end-1) + seg_length / 2;
freq_axis = (params.fm - params.freq_span : params.freq_step : params.fm + params.freq_span).';
freq_offset = freq_axis - params.fm;
num_freq = length(freq_axis);

seg_indices = discretize(ptime_in, time_edges);
ptime_segs = cell(params.num_segments, 1);
for seg = 1:params.num_segments
    ptime_segs{seg} = ptime_in(seg_indices == seg);
end

spectra_matrix = nan(num_freq, params.num_segments);
photon_counts = zeros(params.num_segments, 1);

parfor seg = 1:params.num_segments
    ptime_seg = ptime_segs{seg};
    num_photons = numel(ptime_seg);
    photon_counts(seg) = num_photons;

    if num_photons == 0
        spectra_matrix(:, seg) = nan;
        continue;
    end

    amplitude = abs(nufft(ones(num_photons, 1), ptime_seg, freq_axis));
    if params.use_photon_normalization
        amplitude = amplitude / num_photons;
    end
    spectra_matrix(:, seg) = amplitude;
end

result.spectra_matrix = spectra_matrix;
result.time_centers = time_centers;
result.freq_offset = freq_offset;
result.photon_counts = photon_counts;
result.total_photons = sum(photon_counts);
result.elapsed_time = toc(t_start);
end
